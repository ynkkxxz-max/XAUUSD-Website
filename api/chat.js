import { waitUntil } from '@vercel/functions';
import { callGeminiText, fetchWithTimeout, getEnvConfig } from './_lib/ai.js';
import { getBrainRecall, loadBrain, runWorldDigest, shouldRefreshDigest } from './_lib/brain.js';

export async function POST(request) {
  try {
    const body = await request.json().catch(() => null);
    if (!body || !Array.isArray(body.messages)) {
      return Response.json({ error: 'invalid_messages_payload' }, { status: 400 });
    }

    const env = getEnvConfig();
    const brain = await loadBrain();

    if (shouldRefreshDigest(brain)) {
      waitUntil(runWorldDigest(brain).catch((err) => console.error('[chat] background digest failed:', err?.message || err)));
    }

    let lastUserMsg = '';
    for (const m of body.messages) {
      if (m?.role === 'user' && m?.content) lastUserMsg = String(m.content);
    }

    const brainRecall = getBrainRecall(brain, lastUserMsg);

    // 1) Primary: Google Gemini
    if (env.geminiKey) {
      const sysParts = [];
      const gemContents = [];
      for (const m of body.messages) {
        const txt = String(m?.content || '');
        if (!txt) continue;
        if (m.role === 'system') {
          sysParts.push(txt);
        } else {
          gemContents.push({
            role: m.role === 'assistant' ? 'model' : 'user',
            parts: [{ text: txt }]
          });
        }
      }
      if (brainRecall) sysParts.push(brainRecall);

      const g = await callGeminiText({
        systemText: sysParts.join('\n\n'),
        contents: gemContents,
        temperature: 0.7,
        maxOutputTokens: 8192,
        timeoutMs: 38000
      });

      if (g.ok && g.text) {
        return Response.json({
          id: `kairo-${crypto.randomUUID().replace(/-/g, '').slice(0, 10)}`,
          object: 'chat.completion',
          model: g.model,
          provider: 'gemini',
          choices: [{ index: 0, message: { role: 'assistant', content: g.text }, finish_reason: 'stop' }]
        });
      }
    }

    // 2) Secondary: Groq
    if (env.groqKey) {
      try {
        const gRes = await fetchWithTimeout(
          'https://api.groq.com/openai/v1/chat/completions',
          {
            method: 'POST',
            headers: {
              'Content-Type': 'application/json',
              Authorization: `Bearer ${env.groqKey}`
            },
            body: JSON.stringify({ ...body, model: env.groqModel, stream: false })
          },
          18000
        );
        if (gRes.ok) {
          const data = await gRes.json();
          return Response.json(data);
        }
        console.error('[api/chat] groq status:', gRes.status);
      } catch (err) {
        console.error('[api/chat] groq failed:', err?.message || err);
      }
    }

    // 3) Fallback: Pollinations
    let errStatus = 502;
    let errBody = '{"error":"upstream_unavailable"}';
    for (let attempt = 1; attempt <= 2; attempt++) {
      try {
        const pRes = await fetchWithTimeout(
          'https://text.pollinations.ai/openai',
          {
            method: 'POST',
            headers: { 'Content-Type': 'application/json' },
            body: JSON.stringify({ ...body, stream: false })
          },
          26000
        );
        if (pRes.ok) {
          const text = await pRes.text();
          return new Response(text, {
            status: 200,
            headers: { 'Content-Type': 'application/json; charset=utf-8' }
          });
        }
        errStatus = pRes.status;
        errBody = await pRes.text().catch(() => errBody);
        if ([400, 402, 429, 503].includes(errStatus)) break;
      } catch (err) {
        console.error(`[api/chat] pollinations attempt ${attempt} failed:`, err?.message || err);
      }
    }

    return new Response(errBody, {
      status: errStatus,
      headers: { 'Content-Type': 'application/json; charset=utf-8' }
    });
  } catch (err) {
    console.error('[api/chat] unexpected error:', err?.message || err);
    return Response.json({ error: 'chat_handler_failed' }, { status: 500 });
  }
}
