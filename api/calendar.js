import { fetchUsdCalendarData } from './_lib/ai.js';

export async function GET() {
  try {
    const data = await fetchUsdCalendarData();
    return Response.json(data, {
      headers: {
        'Cache-Control': 'public, s-maxage=300, stale-while-revalidate=60'
      }
    });
  } catch (err) {
    console.error('[api/calendar] error:', err?.message || err);
    return Response.json({ ok: false, events: [] }, { status: 500 });
  }
}
