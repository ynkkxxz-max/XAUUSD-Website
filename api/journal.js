import { evaluateAndLogJournal, loadBrain } from './_lib/brain.js';

export async function POST(request) {
  try {
    const body = await request.json().catch(() => ({}));
    const brain = await loadBrain();
    const journal = await evaluateAndLogJournal(brain, {
      spot: body?.spot || 0,
      signal: body?.signal || null
    });
    return Response.json({ ok: true, journal });
  } catch (err) {
    console.error('[api/journal] error:', err?.message || err);
    return Response.json({ ok: false, journal: [] }, { status: 500 });
  }
}
