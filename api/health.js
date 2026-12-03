import { getEnvConfig } from './_lib/ai.js';
import { loadBrain } from './_lib/brain.js';

export async function GET() {
  try {
    const env = getEnvConfig();
    const brain = await loadBrain();
    const hasRedis = Boolean(env.redisUrl && env.redisToken);

    return Response.json({
      ok: true,
      engine: 'kairo-omni-ai-vercel-v7',
      platform: 'vercel',
      gemini: Boolean(env.geminiKey),
      groq: Boolean(env.groqKey),
      storage: hasRedis ? 'redis' : 'seed-ephemeral',
      selfLearning: true,
      autoLearner: true,
      autoDigestAt: brain.autoDigestAt || '',
      brainFacts: Object.keys(brain.facts || {}).length,
      brainNotes: Array.isArray(brain.notes) ? brain.notes.length : 0,
      journalCount: Array.isArray(brain.journal) ? brain.journal.length : 0,
      learnCount: Number(brain.learnCount || 0)
    });
  } catch (err) {
    console.error('[api/health] error:', err?.message || err);
    return Response.json({ ok: false, error: 'health_check_failed' }, { status: 500 });
  }
}
