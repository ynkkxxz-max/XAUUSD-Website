import { waitUntil } from '@vercel/functions';
import { callGeminiText, extractRssTitles, fetchWithTimeout } from './_lib/ai.js';
import { learnTopic, loadBrain } from './_lib/brain.js';

const WIKI_HEADERS = { 'User-Agent': 'KAIRO-AI/7.1 (https://vercel.app)' };

function cleanSearchQuery(query) {
  let cleanQ = String(query || '').trim();
  cleanQ = cleanQ.replace(/^(please\s+|can you\s+|could you\s+|help me\s+)?(write an essay (about|on)|write about|explain in detail|explain|summarize|tell me about|what do you know about|what is|who is|who was|history of|biography of|define|describe)\s+/i, '');
  cleanQ = cleanQ.replace(/^(\u179F\u17BC\u1798\u17A2\u17D2\u1793\u1780|\u179F\u17BC\u1798\u1787\u17BD\u1799|\u179F\u17BC\u1798|\u1787\u17BD\u1799|\u178F\u17BE\u17A2\u17D2\u1793\u1780\u17A2\u17B6\u1785)?\s*(\u179F\u179A\u179F\u17C1\u179A|\u179A\u17C0\u1794\u179A\u17B6\u1794\u17CB|\u1796\u1793\u17D2\u1799\u179B\u17CB|\u1794\u17D2\u179A\u17B6\u1794\u17CB|\u1794\u1780\u179F\u17D2\u179A\u17B6\u1799|\u179F\u1784\u17D2\u1781\u17C1\u1794)\s*/, '');
  cleanQ = cleanQ.replace(/^(\u179F\u17C6\u178E\u17C1\u179A\u1794\u17C2\u1794\u1796\u1793\u17D2\u1799\u179B\u17CB|\u179F\u17C6\u178E\u17C1\u179A\u17A2\u178F\u17D2\u1790\u17B6\u1792\u17B7\u1794\u17D2\u1794\u17B6\u1799|\u179F\u17C6\u178E\u17C1\u179A|\u17A2\u178F\u17D2\u1790\u1794\u1791|\u1794\u17D2\u179A\u179C\u178F\u17D2\u178F\u17B7\u179F\u1784\u17D2\u1781\u17C1\u1794|\u1794\u17D2\u179A\u179C\u178F\u17D2\u178F\u17B7|\u1787\u17B8\u179C\u1794\u17D2\u179A\u179C\u178F\u17D2\u178F\u17B7|\u17A2\u17C6\u1796\u17B8|\u1796\u17B8)\s*/, '');
  cleanQ = cleanQ.replace(/^(\u178F\u17BE|\u17A2\u17D2\u179C\u17B8\u1791\u17C5\u1787\u17B6|\u1793\u179A\u178E\u17B6\u1787\u17B6|\u1794\u17D2\u179A\u17B6\u1794\u17CB\u1796\u17B8)\s*/, '');
  cleanQ = cleanQ.replace(/^(\u8BF7\u5E2E\u6211|\u8BF7\u4F60|\u8BF7|\u5E2E\u6211)?(\u5199\u4E00\u7BC7\u5173\u4E8E|\u5199\u4E00\u4E0B|\u8BE6\u7EC6\u89E3\u91CA|\u89E3\u91CA\u4E00\u4E0B|\u4ECB\u7ECD\u4E00\u4E0B|\u4EC0\u4E48\u662F|\u8C01\u662F|\u5173\u4E8E)\s*/, '');
  cleanQ = cleanQ.replace(/\s*(\u178A\u17C4\u1799\u1795\u17D2\u17A2\u17C2\u1780\u179B\u17BE\u1780\u17B6\u179A\u1796\u17B7\u178F|\u17B1\u17D2\u1799\u1794\u17B6\u1793\u1785\u17D2\u1794\u17B6\u179F\u17CB|\u17B1\u17D2\u1799\u1794\u17B6\u1793\u179B\u1798\u17D2\u17A2\u17B7\u178F|\u1782\u17BA\u1787\u17B6\u17A2\u17D2\u179C\u17B8|\u1787\u17B6\u17A2\u17D2\u179C\u17B8|\u1787\u17B6\u1793\u179A\u178E\u17B6|\u178A\u17BC\u1785\u1798\u17D2\u178F\u17C1\u1785|\u1798\u17B6\u1793\u1793\u17D0\u1799\u178A\u17BC\u1785\u1798\u17D2\u178F\u17C1\u1785|\u7684\u4F5C\u6587|\u662F\u4EC0\u4E48|\u662F\u8C01)\s*[?\uFF1F\u17D4.\s]*$/, '');
  return cleanQ.replace(/^[?\uFF1F\u17D4.\s"'\u00AB\u00BB]+|[?\uFF1F\u17D4.\s"'\u00AB\u00BB]+$/g, '') || String(query || '').trim();
}

export async function GET(request) {
  try {
    const url = new URL(request.url);
    const query = (url.searchParams.get('q') || '').trim();
    const reqLang = (url.searchParams.get('lang') || '').trim().toLowerCase();
    const snippets = [];
    let resolvedTopic = query;

    if (query) {
      const cleanQ = cleanSearchQuery(query);
      resolvedTopic = cleanQ;
      const variants = [cleanQ];
      const storyMatch = cleanQ.match(/^\u179A\u17BF\u1784\s*(.+)$/);
      if (storyMatch && storyMatch[1].trim().length >= 3) variants.push(storyMatch[1].trim());

      const isAscii = /^[A-Za-z0-9\s.,\-:/]+$/.test(cleanQ);
      let wikiLangs = ['en'];
      if (/[\u3040-\u30FF]/.test(cleanQ)) wikiLangs = ['ja', 'en'];
      else if (/[\uAC00-\uD7AF]/.test(cleanQ)) wikiLangs = ['ko', 'en'];
      else if (/[\u1780-\u17FF]/.test(cleanQ)) wikiLangs = ['km', 'en'];
      else if (/[\u4E00-\u9FFF]/.test(cleanQ)) wikiLangs = ['zh', 'en'];
      else if (/^[a-z]{2}$/.test(reqLang) && reqLang !== 'en' && !isAscii) wikiLangs = [reqLang, 'en'];

      const enBridgeTitles = [];
      for (const vQuery of variants) {
        for (const wl of wikiLangs) {
          try {
            const wUrl = `https://${wl}.wikipedia.org/w/api.php?action=query&generator=search&gsrsearch=${encodeURIComponent(vQuery)}&gsrlimit=2&prop=extracts|langlinks&exchars=1800&explaintext=1&lllang=en&format=json`;
            const wRes = await fetchWithTimeout(wUrl, { headers: WIKI_HEADERS }, 4000);
            if (wRes.ok) {
              const data = await wRes.json();
              const pages = Object.values(data?.query?.pages || {});
              for (const pg of pages) {
                const ext = String(pg.extract || '').trim();
                if (ext.length > 40) {
                  snippets.push(`[${wl}.wiki: ${pg.title}] ${ext.length > 1200 ? `${ext.slice(0, 1200)}...` : ext}`);
                }
                if (wl !== 'en' && Array.isArray(pg.langlinks)) {
                  for (const ll of pg.langlinks) {
                    if (ll['*'] && !enBridgeTitles.includes(ll['*'])) enBridgeTitles.push(ll['*']);
                  }
                }
              }
            }
          } catch (err) {
            console.error(`[api/search] ${wl}.wiki error:`, err?.message || err);
          }
          if (snippets.length >= 2 || enBridgeTitles.length > 0) break;
        }
        if (snippets.length >= 2 || enBridgeTitles.length > 0) break;
      }

      // AI Query Planner fallback
      if (snippets.length === 0 && enBridgeTitles.length === 0 && cleanQ.length >= 4) {
        const plan = await callGeminiText({
          systemText: 'Convert the user question/topic into 1-2 short canonical English Wikipedia article titles or search queries separated by |. Output ONLY the keywords.',
          contents: [{ role: 'user', parts: [{ text: query }] }],
          temperature: 0.2,
          maxOutputTokens: 80,
          timeoutMs: 8000
        });
        if (plan.ok && plan.text) {
          for (const subQ of plan.text.split('|').slice(0, 2)) {
            const sq = subQ.trim();
            if (sq.length >= 2) {
              try {
                const pUrl = `https://en.wikipedia.org/w/api.php?action=query&generator=search&gsrsearch=${encodeURIComponent(sq)}&gsrlimit=1&prop=extracts&exchars=1600&explaintext=1&format=json`;
                const pRes = await fetchWithTimeout(pUrl, { headers: WIKI_HEADERS }, 3500);
                if (pRes.ok) {
                  const data = await pRes.json();
                  for (const pg of Object.values(data?.query?.pages || {})) {
                    const ext = String(pg.extract || '').trim();
                    if (ext.length > 40) {
                      snippets.push(`[en.wiki: ${pg.title}] ${ext.length > 1200 ? `${ext.slice(0, 1200)}...` : ext}`);
                    }
                  }
                }
              } catch (err) {
                console.error('[api/search] planner wiki error:', err?.message || err);
              }
            }
          }
        }
      }

      if (enBridgeTitles.length > 0) {
        try {
          const titlesParam = enBridgeTitles.slice(0, 2).map((t) => encodeURIComponent(t)).join('|');
          const enRes = await fetchWithTimeout(
            `https://en.wikipedia.org/w/api.php?action=query&titles=${titlesParam}&prop=extracts&exchars=1600&explaintext=1&format=json`,
            { headers: WIKI_HEADERS },
            3500
          );
          if (enRes.ok) {
            const data = await enRes.json();
            for (const pg of Object.values(data?.query?.pages || {})) {
              const ext = String(pg.extract || '').trim();
              if (ext.length > 40) {
                snippets.push(`[en.wiki: ${pg.title}] ${ext.length > 1400 ? `${ext.slice(0, 1400)}...` : ext}`);
              }
            }
          }
        } catch (err) {
          console.error('[api/search] en bridge error:', err?.message || err);
        }
      }

      const wantsNews = /(news|today|latest|current|price|world|global|president|war|economy|rate|sport|\u1796\u17D0\u178F\u17CC\u1798\u17B6\u1793|\u178A\u17C6\u178E\u17B9\u1784|\u1790\u17D2\u1784\u17C3\u1793\u17C1\u17C7|\u17A5\u17A1\u17BC\u179C|\u1790\u17D2\u1798\u17B8\u17D7|\u1796\u17B7\u1797\u1796\u179B\u17C4\u1780|\u17A2\u1793\u17D2\u178F\u179A\u1787\u17B6\u178F\u17B7|\u178F\u1798\u17D2\u179B\u17C3|\u179F\u17C1\u178A\u17D2\u178B\u1780\u17B7\u1785\u17D2\u1785|\u65B0\u95FB|\u4ECA\u5929|\u6700\u65B0|\u4E16\u754C|\u56FD\u9645|\u4EF7\u683C)/i.test(query);
      if (wantsNews || snippets.length === 0) {
        try {
          let gnTopic = cleanQ;
          if (/(\u1798\u17B6\u179F|XAU)/i.test(gnTopic)) gnTopic = 'gold price XAU USD market';
          else if (/(\u1796\u17B7\u1797\u1796\u179B\u17C4\u1780|\u17A2\u1793\u17D2\u178F\u179A\u1787\u17B6\u178F\u17B7)/.test(gnTopic)) gnTopic = 'world breaking news today';
          const gnRes = await fetchWithTimeout(
            `https://news.google.com/rss/search?q=${encodeURIComponent(gnTopic)}&hl=en-US&gl=US&ceid=US:en`,
            { headers: WIKI_HEADERS },
            4500
          );
          if (gnRes.ok) {
            const titles = extractRssTitles(await gnRes.text(), 5);
            if (titles.length > 0) snippets.push(`[Live Global News Headlines]\n${titles.map((t) => `• ${t}`).join('\n')}`);
          }
        } catch (err) {
          console.error('[api/search] google news error:', err?.message || err);
        }
      }

      if (snippets.length === 0) {
        try {
          const ddgRes = await fetchWithTimeout(
            `https://api.duckduckgo.com/?q=${encodeURIComponent(cleanQ)}&format=json&no_html=1&skip_disambig=1`,
            { headers: WIKI_HEADERS },
            3500
          );
          if (ddgRes.ok) {
            const ddg = await ddgRes.json();
            if (ddg.AbstractText) snippets.push(`[DDG: ${ddg.Heading}] ${ddg.AbstractText}`);
            else if (ddg.RelatedTopics?.[0]?.Text) snippets.push(`[DDG] ${ddg.RelatedTopics[0].Text}`);
          }
        } catch (err) {
          console.error('[api/search] ddg error:', err?.message || err);
        }
      }
    }

    const summary = snippets.join('\n\n').slice(0, 2600);
    if (query && snippets.length > 0) {
      waitUntil((async () => {
        const brain = await loadBrain();
        await learnTopic(brain, { topic: resolvedTopic, summary, kind: 'fact' });
      })().catch((err) => console.error('[api/search] learn error:', err?.message || err)));
    }

    return Response.json(
      { ok: snippets.length > 0, topic: resolvedTopic, summary },
      {
        headers: {
          'Cache-Control': 'public, s-maxage=300, stale-while-revalidate=60'
        }
      }
    );
  } catch (err) {
    console.error('[api/search] unexpected error:', err?.message || err);
    return Response.json({ ok: false, topic: '', summary: '' }, { status: 500 });
  }
}
