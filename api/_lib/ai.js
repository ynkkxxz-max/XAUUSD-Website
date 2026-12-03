export function getEnvConfig() {
  const modelsRaw = process.env.GEMINI_MODELS || 'gemini-flash-lite-latest,gemini-flash-latest,gemma-4-31b-it';
  return {
    geminiKey: (process.env.GEMINI_API_KEY || '').trim(),
    geminiModels: modelsRaw.split(',').map((s) => s.trim()).filter(Boolean),
    groqKey: (process.env.GROQ_API_KEY || '').trim(),
    groqModel: (process.env.GROQ_MODEL || 'llama-3.3-70b-versatile').trim(),
    hfToken: (process.env.HF_TOKEN || '').trim(),
    redisUrl: (process.env.UPSTASH_REDIS_REST_URL || process.env.KV_REST_API_URL || '').trim().replace(/\/+$/, ''),
    redisToken: (process.env.UPSTASH_REDIS_REST_TOKEN || process.env.KV_REST_API_TOKEN || '').trim()
  };
}

export async function fetchWithTimeout(url, options = {}, timeoutMs = 12000) {
  const ctrl = new AbortController();
  const tid = setTimeout(() => ctrl.abort(), timeoutMs);
  try {
    return await fetch(url, { ...options, signal: ctrl.signal });
  } finally {
    clearTimeout(tid);
  }
}

export function decodeXmlEntities(str) {
  return String(str || '')
    .replace(/<!\[CDATA\[([\s\S]*?)\]\]>/g, '$1')
    .replace(/&amp;/g, '&')
    .replace(/&lt;/g, '<')
    .replace(/&gt;/g, '>')
    .replace(/&quot;/g, '"')
    .replace(/&#39;/g, "'")
    .replace(/&#(\d+);/g, (_, n) => String.fromCharCode(Number(n)))
    .trim();
}

export function extractRssTitles(xmlStr, limit = 5) {
  const titles = [];
  const items = String(xmlStr || '').match(/<item\b[\s\S]*?<\/item>/gi) || [];
  for (const item of items) {
    const m = item.match(/<title\b[^>]*>([\s\S]*?)<\/title>/i);
    if (m && m[1]) {
      const clean = decodeXmlEntities(m[1]);
      if (clean && !titles.includes(clean)) {
        titles.push(clean);
        if (titles.length >= limit) break;
      }
    }
  }
  return titles;
}

export function formatBkkTime(dateInput = new Date(), withDate = true) {
  const dt = dateInput instanceof Date ? dateInput : new Date(dateInput);
  if (Number.isNaN(dt.getTime())) return String(dateInput || '');
  const parts = new Intl.DateTimeFormat('en-CA', {
    timeZone: 'Asia/Bangkok',
    year: 'numeric',
    month: '2-digit',
    day: '2-digit',
    hour: '2-digit',
    minute: '2-digit',
    hour12: false
  }).formatToParts(dt);
  const map = Object.fromEntries(parts.map((p) => [p.type, p.value]));
  return withDate
    ? `${map.year}-${map.month}-${map.day} ${map.hour}:${map.minute} GMT+7`
    : `${map.year}-${map.month}-${map.day}`;
}

export async function callGeminiText({
  systemText = '',
  contents = [],
  temperature = 0.7,
  maxOutputTokens = 4096,
  timeoutMs = 38000
}) {
  const { geminiKey, geminiModels } = getEnvConfig();
  if (!geminiKey) {
    return { ok: false, text: '', model: '', error: 'missing_gemini_api_key' };
  }
  const payload = {
    contents,
    generationConfig: { temperature, maxOutputTokens }
  };
  if (systemText) {
    payload.systemInstruction = { parts: [{ text: systemText }] };
  }
  const body = JSON.stringify(payload);

  for (const model of geminiModels) {
    try {
      const url = `https://generativelanguage.googleapis.com/v1beta/models/${encodeURIComponent(model)}:generateContent`;
      const res = await fetchWithTimeout(
        url,
        {
          method: 'POST',
          headers: {
            'Content-Type': 'application/json',
            'x-goog-api-key': geminiKey
          },
          body
        },
        timeoutMs
      );
      if (!res.ok) {
        const errBody = await res.text().catch(() => '');
        console.error(`[gemini] ${model} HTTP ${res.status}: ${errBody.slice(0, 200)}`);
        continue;
      }
      const data = await res.json();
      const parts = data?.candidates?.[0]?.content?.parts || [];
      const text = parts.map((p) => p.text || '').join('').trim();
      if (text) return { ok: true, text, model, error: '' };
    } catch (err) {
      console.error(`[gemini] ${model} failed:`, err?.message || err);
    }
  }
  return { ok: false, text: '', model: '', error: 'gemini_unavailable' };
}

export async function fetchUsdCalendarData() {
  const events = [];
  try {
    const res = await fetchWithTimeout('https://nfs.faireconomy.media/ff_calendar_thisweek.json', {}, 6000);
    if (res.ok) {
      const ff = await res.json();
      if (Array.isArray(ff)) {
        for (const ev of ff) {
          if (ev.country === 'USD' && (ev.impact === 'High' || ev.impact === 'Medium')) {
            events.push({
              title: String(ev.title || ''),
              impact: String(ev.impact || ''),
              time: formatBkkTime(ev.date),
              forecast: String(ev.forecast || ''),
              previous: String(ev.previous || '')
            });
          }
        }
      }
    }
  } catch (err) {
    console.error('[calendar] fetch failed:', err?.message || err);
  }
  return { ok: events.length > 0, events };
}

export async function fetchWorldFeedData(fxCurrencies = ['KHR', 'THB', 'CNY', 'EUR', 'JPY', 'GBP', 'VND', 'AUD', 'SGD']) {
  const fx = {};
  const headlines = [];

  const [fxRes, bbcRes, gnRes] = await Promise.allSettled([
    fetchWithTimeout('https://open.er-api.com/v6/latest/USD', {}, 4500),
    fetchWithTimeout('https://feeds.bbci.co.uk/news/world/rss.xml', {}, 5000),
    fetchWithTimeout('https://news.google.com/rss/search?q=world+economy+OR+gold+price+when:2d&hl=en-US&gl=US&ceid=US:en', {}, 5000)
  ]);

  if (fxRes.status === 'fulfilled' && fxRes.value.ok) {
    try {
      const fxData = await fxRes.value.json();
      if (fxData?.rates) {
        for (const c of fxCurrencies) {
          if (fxData.rates[c]) fx[c] = Math.round(Number(fxData.rates[c]) * 10000) / 10000;
        }
      }
    } catch (err) {
      console.error('[world] fx parse error:', err?.message || err);
    }
  }

  for (const rssResult of [bbcRes, gnRes]) {
    if (rssResult.status === 'fulfilled' && rssResult.value.ok) {
      try {
        const xml = await rssResult.value.text();
        for (const t of extractRssTitles(xml, 5)) {
          if (!headlines.includes(t)) headlines.push(t);
        }
      } catch (err) {
        console.error('[world] rss parse error:', err?.message || err);
      }
    }
  }

  return {
    ok: Object.keys(fx).length > 0 || headlines.length > 0,
    updatedAt: formatBkkTime(new Date()),
    fx,
    headlines: headlines.slice(0, 8)
  };
}
