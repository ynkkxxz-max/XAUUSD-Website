import { fetchWithTimeout, getEnvConfig } from './_lib/ai.js';

export async function GET(request) {
  try {
    const url = new URL(request.url);
    const prompt = (url.searchParams.get('prompt') || '').trim();
    const wRaw = parseInt(url.searchParams.get('w') || '768', 10);
    const hRaw = parseInt(url.searchParams.get('h') || '768', 10);
    const w = Number.isFinite(wRaw) ? Math.max(256, Math.min(1280, wRaw)) : 768;
    const h = Number.isFinite(hRaw) ? Math.max(256, Math.min(1280, hRaw)) : 768;
    const seed = /^\d+$/.test(url.searchParams.get('seed') || '') ? url.searchParams.get('seed') : String(Math.floor(Math.random() * 999999));

    if (!prompt) {
      return Response.json({ error: 'missing_prompt' }, { status: 400 });
    }

    const { hfToken } = getEnvConfig();
    if (hfToken) {
      try {
        const hfRes = await fetchWithTimeout(
          'https://router.huggingface.co/hf-inference/models/black-forest-labs/FLUX.1-schnell',
          {
            method: 'POST',
            headers: {
              Authorization: `Bearer ${hfToken}`,
              'Content-Type': 'application/json'
            },
            body: JSON.stringify({ inputs: prompt, parameters: { width: w, height: h } })
          },
          28000
        );
        if (hfRes.ok) {
          const buf = Buffer.from(await hfRes.arrayBuffer());
          if (buf.length > 4096) {
            return new Response(buf, {
              status: 200,
              headers: {
                'Content-Type': hfRes.headers.get('content-type') || 'image/jpeg',
                'Cache-Control': 'public, max-age=3600'
              }
            });
          }
        }
      } catch (err) {
        console.error('[api/image] hf failed:', err?.message || err);
      }
    }

    try {
      const pUrl = `https://image.pollinations.ai/prompt/${encodeURIComponent(prompt)}?width=${w}&height=${h}&nologo=true&seed=${seed}`;
      const pRes = await fetchWithTimeout(pUrl, {}, 16000);
      const ct = pRes.headers.get('content-type') || '';
      if (pRes.ok && ct.startsWith('image/')) {
        const buf = Buffer.from(await pRes.arrayBuffer());
        if (buf.length > 4096) {
          return new Response(buf, {
            status: 200,
            headers: {
              'Content-Type': ct,
              'Cache-Control': 'public, max-age=3600'
            }
          });
        }
      }
    } catch (err) {
      console.error('[api/image] pollinations failed:', err?.message || err);
    }

    return Response.json({ error: 'image_service_busy' }, { status: 503 });
  } catch (err) {
    console.error('[api/image] unexpected error:', err?.message || err);
    return Response.json({ error: 'image_handler_failed' }, { status: 500 });
  }
}
