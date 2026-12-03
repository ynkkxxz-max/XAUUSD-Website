import { getEnvConfig } from './_lib/ai.js';
import {
  learnTopic,
  loadBrain,
  runAutoNoteDistill,
  runWorldDigest,
  saveBrain
} from './_lib/brain.js';

function formatLearnResponse(brain) {
  const { redisUrl, redisToken } = getEnvConfig();
  const factEntries = Object.entries(brain.facts || {}).map(([k, v]) => {
    const sum = typeof v === 'string' ? v : String(v?.summary || '');
    return {
      topic: typeof v === 'object' && v?.topic ? String(v.topic) : k,
      learned: typeof v === 'object' && v?.learned ? String(v.learned) : '',
      preview: sum.slice(0, 140)
    };
  });

  return {
    ok: true,
    storage: redisUrl && redisToken ? 'redis' : 'seed-ephemeral',
    learnCount: Number(brain.learnCount || 0),
    facts: Object.keys(brain.facts || {}).length,
    notes: Array.isArray(brain.notes) ? brain.notes : [],
    factsList: factEntries.slice(-20),
    journalCount: Array.isArray(brain.journal) ? brain.journal.length : 0,
    autoDigestAt: brain.autoDigestAt || '',
    updatedAt: brain.updatedAt || ''
  };
}

export async function GET() {
  try {
    const brain = await loadBrain();
    return Response.json(formatLearnResponse(brain));
  } catch (err) {
    console.error('[api/learn GET] error:', err?.message || err);
    return Response.json({ ok: false, error: 'learn_get_failed' }, { status: 500 });
  }
}

export async function POST(request) {
  try {
    const body = await request.json().catch(() => ({}));
    const brain = await loadBrain();
    const act = String(body?.action || '');

    if (act === 'world_digest') {
      await runWorldDigest(brain);
    } else if (act === 'delete_note' && body?.idx !== undefined && body?.idx !== null) {
      const idx = parseInt(body.idx, 10);
      if (Number.isInteger(idx) && idx > 0 && idx < (brain.notes || []).length) {
        brain.notes.splice(idx, 1);
        await saveBrain(brain);
      }
    } else if (body?.mode === 'auto' && body?.userText) {
      await runAutoNoteDistill(brain, String(body.userText));
    } else if (body?.summary) {
      await learnTopic(brain, {
        topic: String(body.topic || 'Direct'),
        summary: String(body.summary),
        kind: String(body.kind || 'note'),
        keywords: Array.isArray(body.keywords) ? body.keywords : []
      });
    }

    return Response.json(formatLearnResponse(brain));
  } catch (err) {
    console.error('[api/learn POST] error:', err?.message || err);
    return Response.json({ ok: false, error: 'learn_post_failed' }, { status: 500 });
  }
}
