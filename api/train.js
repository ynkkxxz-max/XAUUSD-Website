import { loadBrain, runWorldDigest } from './_lib/brain.js';

export async function GET() {
  try {
    const brain = await loadBrain();
    await runWorldDigest(brain);
    return Response.json({
      ok: true,
      facts: Object.keys(brain.facts || {}).length,
      notes: Array.isArray(brain.notes) ? brain.notes.length : 0,
      learnCount: Number(brain.learnCount || 0)
    });
  } catch (err) {
    console.error('[api/train] error:', err?.message || err);
    return Response.json({ ok: false, error: 'train_failed' }, { status: 500 });
  }
}
