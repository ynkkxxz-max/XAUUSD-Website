import { SEED_BRAIN } from './seedBrain.js';
import {
  callGeminiText,
  fetchUsdCalendarData,
  fetchWorldFeedData,
  formatBkkTime,
  getEnvConfig
} from './ai.js';

const REDIS_KEY = 'kairo:brain:v7';
const STOP_WORDS = new Set([
  'the', 'and', 'for', 'that', 'with', 'this', 'from', 'what', 'how', 'why', 'who', 'are', 'was', 'about', 'explain', 'write'
]);

// Warm Fluid Compute instance state (automatically backed by Upstash/KV Redis when env vars are set)
let warmBrain = null;
let warmLoadedAt = 0;

function cloneSeedBrain() {
  return JSON.parse(JSON.stringify({
    version: 7,
    updatedAt: new Date().toISOString(),
    autoDigestAt: SEED_BRAIN.autoDigestAt || '',
    lastDigestMs: 0,
    learnCount: SEED_BRAIN.learnCount || 9,
    notes: Array.isArray(SEED_BRAIN.notes) ? SEED_BRAIN.notes : [],
    facts: SEED_BRAIN.facts || {},
    journal: Array.isArray(SEED_BRAIN.journal) ? SEED_BRAIN.journal : [],
    world: SEED_BRAIN.world || {}
  }));
}

async function redisFetch(commandPath, method = 'GET', bodyObj = null) {
  const { redisUrl, redisToken } = getEnvConfig();
  if (!redisUrl || !redisToken) return null;
  try {
    const res = await fetch(`${redisUrl}${commandPath}`, {
      method,
      headers: {
        Authorization: `Bearer ${redisToken}`,
        ...(bodyObj ? { 'Content-Type': 'application/json' } : {})
      },
      ...(bodyObj ? { body: JSON.stringify(bodyObj) } : {})
    });
    if (!res.ok) return null;
    return await res.json();
  } catch (err) {
    console.error('[brain] redis fetch failed:', err?.message || err);
    return null;
  }
}

export async function loadBrain() {
  const { redisUrl, redisToken } = getEnvConfig();
  const hasRedis = Boolean(redisUrl && redisToken);

  if (warmBrain && (!hasRedis || Date.now() - warmLoadedAt < 25000)) {
    return warmBrain;
  }

  let brain = cloneSeedBrain();
  if (hasRedis) {
    const resp = await redisFetch(`/get/${encodeURIComponent(REDIS_KEY)}`);
    if (resp && typeof resp.result === 'string' && resp.result.trim()) {
      try {
        const parsed = JSON.parse(resp.result);
        brain = {
          ...brain,
          ...parsed,
          facts: { ...brain.facts, ...(parsed.facts || {}) },
          notes: Array.isArray(parsed.notes) && parsed.notes.length ? parsed.notes : brain.notes,
          journal: Array.isArray(parsed.journal) ? parsed.journal : brain.journal
        };
      } catch (err) {
        console.error('[brain] redis parse error:', err?.message || err);
      }
    }
  }
  warmBrain = brain;
  warmLoadedAt = Date.now();
  return brain;
}

export async function saveBrain(brain) {
  brain.updatedAt = new Date().toISOString();
  warmBrain = brain;
  warmLoadedAt = Date.now();
  const { redisUrl, redisToken } = getEnvConfig();
  if (redisUrl && redisToken) {
    await redisFetch(`/set/${encodeURIComponent(REDIS_KEY)}`, 'POST', JSON.stringify(brain));
  }
}

export function extractBrainKeywords(text) {
  const out = new Set();
  const matches = String(text || '').toLowerCase().match(/[a-z0-9]{3,}|[\u1780-\u17FF]{3,}|[\u4E00-\u9FFF\u3040-\u30FF\uAC00-\uD7AF]{2,}/g) || [];
  for (const w of matches) {
    if (!STOP_WORDS.has(w)) {
      out.add(w);
      if (out.size >= 18) break;
    }
  }
  return Array.from(out);
}

export async function learnTopic(brain, { topic, summary, kind = 'fact', keywords = [] }) {
  const tClean = String(topic || '').trim();
  const sClean = String(summary || '').trim();
  if (tClean.length < 2 || sClean.length < 8) return false;

  if (kind === 'note') {
    const entry = tClean === 'Direct' ? sClean : `${tClean}: ${sClean}`;
    const lower = entry.toLowerCase();
    const exists = (brain.notes || []).some((n) => String(n).toLowerCase() === lower);
    if (!exists) {
      brain.notes = [...(brain.notes || []), entry].slice(-60);
      brain.learnCount = Number(brain.learnCount || 0) + 1;
      await saveBrain(brain);
      return true;
    }
    return false;
  }

  const key = tClean.toLowerCase().slice(0, 80);
  const clippedSummary = sClean.length > 2000 ? `${sClean.slice(0, 2000)}...` : sClean;
  const kwSet = new Set();
  for (const kw of keywords || []) {
    if (kw && String(kw).trim().length >= 2) kwSet.add(String(kw).trim().toLowerCase());
  }
  for (const ak of extractBrainKeywords(`${tClean} ${clippedSummary.slice(0, 320)}`)) {
    kwSet.add(ak);
  }

  brain.facts = brain.facts || {};
  brain.facts[key] = {
    topic: tClean,
    keywords: Array.from(kwSet).slice(0, 24),
    summary: clippedSummary,
    learned: formatBkkTime(new Date()).slice(0, 16)
  };

  const keys = Object.keys(brain.facts);
  if (keys.length > 350) {
    delete brain.facts[keys[0]];
  }
  brain.learnCount = Number(brain.learnCount || 0) + 1;
  await saveBrain(brain);
  return true;
}

export function getBrainRecall(brain, query) {
  const out = [];
  if (Array.isArray(brain.notes) && brain.notes.length > 0) {
    out.push(`Long-Term Learned Rules & User Memory:\n- ${brain.notes.slice(-6).join('\n- ')}`);
  }

  const ql = String(query || '').toLowerCase();
  const isCodeReq = /(code|html|css|javascript|python|website|webpage|app|game|calculator|\u1780\u17BC\u178A|\u179C\u17C1\u1794\u179F\u17B6\u1799|\u1780\u1798\u17D2\u1798\u179C\u17B7\u1792\u17B8)/i.test(query || '');
  const wantsNewsOrMarket = !isCodeReq && /(news|world|today|gold|xau|buy|sell|price|fx|dollar|market|\u1796\u17D0\u178F\u17CC\u1798\u17B6\u1793|\u1796\u17B7\u1797\u1796\u179B\u17C4\u1780|\u1798\u17B6\u179F|\u1790\u17D2\u1784\u17C3\u1793\u17C1\u17C7)/i.test(query || '');

  if (!isCodeReq && query && brain.facts) {
    const qTokens = extractBrainKeywords(query);
    const scored = [];
    for (const [k, v] of Object.entries(brain.facts)) {
      const sum = typeof v === 'string' ? v : String(v?.summary || '');
      const kws = Array.isArray(v?.keywords) ? v.keywords : [];
      let score = 0;
      if (k.length >= 3 && (ql.includes(k) || k.includes(ql))) score += 8;
      for (const kw of kws) {
        if (String(kw).length >= 2 && ql.includes(String(kw))) score += 4;
      }
      const sumLow = sum.toLowerCase();
      for (const qt of qTokens) {
        if (sumLow.includes(qt)) score += 2;
      }
      if (wantsNewsOrMarket && k.startsWith('daily world digest')) score += 7;
      if (score > 0 && sum) scored.push({ key: k, sum, score });
    }
    scored.sort((a, b) => b.score - a.score);
    for (const hit of scored.slice(0, 4)) {
      out.push(`Brain Memory [${hit.key}]: ${hit.sum.slice(0, 900)}`);
    }
  }

  if (wantsNewsOrMarket && Array.isArray(brain.journal) && brain.journal.length > 0) {
    const closed = brain.journal.filter((j) => j.status && j.status !== 'OPEN').slice(-3);
    if (closed.length > 0) {
      out.push(
        `Recent XAU/USD Self-Review Lessons:\n${closed.map((j) => `- ${j.time}: ${j.action} Entry $${j.entryLow}-$${j.entryHigh} -> ${j.status} (${j.lesson})`).join('\n')}`
      );
    }
  }
  return out.join('\n\n');
}

export function shouldRefreshDigest(brain) {
  return !brain.lastDigestMs || Date.now() - Number(brain.lastDigestMs) >= 30 * 60 * 1000;
}

export async function runWorldDigest(brain) {
  const [world, cal] = await Promise.all([
    fetchWorldFeedData(['KHR', 'THB', 'CNY', 'EUR', 'JPY', 'GBP']),
    fetchUsdCalendarData()
  ]);

  const highCal = (cal.events || [])
    .filter((e) => e.impact === 'High')
    .slice(0, 4)
    .map((e) => `${e.title} (${e.time})`);

  const fxSummary = Object.entries(world.fx || {}).map(([k, v]) => `USD/${k}=${v}`).join(', ');
  const rawBrief = `FX: ${fxSummary}\nHeadlines:\n- ${(world.headlines || []).join('\n- ')}\nUSD Calendar: ${highCal.join('; ')}`;

  let summary = rawBrief;
  if ((world.headlines || []).length > 0) {
    const g = await callGeminiText({
      systemText: 'Distill a crisp, factual Daily World & Market Intelligence Briefing (max 160 words) covering global breaking events, macro/Fed/Gold drivers, and FX rates. Zero fluff.',
      contents: [{ role: 'user', parts: [{ text: rawBrief }] }],
      temperature: 0.3,
      maxOutputTokens: 450,
      timeoutMs: 18000
    });
    if (g.ok && g.text) summary = g.text;
  }

  if (world.ok) {
    const bkkNow = formatBkkTime(new Date());
    const dayKey = formatBkkTime(new Date(), false);
    brain.autoDigestAt = bkkNow;
    brain.lastDigestMs = Date.now();
    brain.world = world;
    await learnTopic(brain, {
      topic: `Daily World Digest ${dayKey}`,
      summary,
      kind: 'fact',
      keywords: ['world', 'news', 'daily', 'digest', 'gold', 'xau', 'fed', 'fx', 'today', 'economy', 'khr', 'usd']
    });
  }
  return brain;
}

export async function runAutoNoteDistill(brain, userText) {
  const cleaned = String(userText || '').trim();
  if (cleaned.length < 10 || cleaned.length > 500) return false;
  const g = await callGeminiText({
    systemText: 'Look at the user message carefully. Extract ONLY a genuinely lasting user preference, name, personal fact, risk rule, goal, or correction (for example: "Preference: prefers short answers" or "User Fact: capital is $500"). If the message is just a general question or casual greeting with zero personal preference/correction/lasting rule, reply strictly with NONE.',
    contents: [{ role: 'user', parts: [{ text: cleaned }] }],
    temperature: 0.1,
    maxOutputTokens: 80,
    timeoutMs: 12000
  });
  if (g.ok && g.text && !/^none\b/i.test(g.text) && g.text.length >= 8 && g.text.length <= 220) {
    return await learnTopic(brain, { topic: 'Auto-Learned', summary: g.text, kind: 'note' });
  }
  return false;
}

export async function evaluateAndLogJournal(brain, { spot = 0, signal = null }) {
  const numSpot = Number(spot || 0);
  const jList = Array.isArray(brain.journal) ? [...brain.journal] : [];

  if (numSpot > 1000) {
    for (const entry of jList) {
      if (entry.status === 'OPEN') {
        const isBuy = entry.action === 'BUY';
        const tp1 = Number(entry.tp1);
        const sl = Number(entry.sl);
        if ((isBuy && numSpot >= tp1) || (!isBuy && numSpot <= tp1)) {
          entry.status = 'WIN';
          entry.lesson = `${entry.action} hit TP1 $${tp1} at Spot $${numSpot} (Conf ${entry.conf}%)`;
          await learnTopic(brain, { topic: 'Trading Lesson', summary: entry.lesson, kind: 'note' });
        } else if ((isBuy && numSpot <= sl) || (!isBuy && numSpot >= sl)) {
          entry.status = 'LOSS';
          entry.lesson = `${entry.action} hit SL $${sl} at Spot $${numSpot} (watch volatility)`;
          await learnTopic(brain, { topic: 'Trading Lesson', summary: entry.lesson, kind: 'note' });
        }
      }
    }
  }

  if (signal && signal.action) {
    const lastOpen = jList[jList.length - 1];
    const sameRecent = Boolean(
      lastOpen &&
      lastOpen.status === 'OPEN' &&
      lastOpen.action === String(signal.action) &&
      Math.abs(Number(lastOpen.entryLow) - Number(signal.entryLow)) < 2.0
    );
    if (!sameRecent) {
      jList.push({
        time: formatBkkTime(new Date()).slice(0, 16),
        action: String(signal.action),
        entryLow: Number(signal.entryLow),
        entryHigh: Number(signal.entryHigh),
        sl: Number(signal.sl),
        tp1: Number(signal.tp1),
        conf: parseInt(signal.confidence, 10) || 0,
        status: 'OPEN',
        lesson: ''
      });
      if (jList.length > 30) jList.splice(0, jList.length - 30);
    }
  }

  brain.journal = jList;
  await saveBrain(brain);
  return jList;
}
