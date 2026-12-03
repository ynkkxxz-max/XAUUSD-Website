import { fetchWorldFeedData } from './_lib/ai.js';

export async function GET() {
  try {
    const data = await fetchWorldFeedData();
    return Response.json(data, {
      headers: {
        'Cache-Control': 'public, s-maxage=120, stale-while-revalidate=60'
      }
    });
  } catch (err) {
    console.error('[api/world] error:', err?.message || err);
    return Response.json({ ok: false, fx: {}, headlines: [] }, { status: 500 });
  }
}
