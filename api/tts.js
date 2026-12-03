import { createHash, randomUUID } from 'node:crypto';
import WebSocket from 'ws';
import { VOICE_MAP } from './_lib/voices.js';

const EDGE_TOKEN = '6A5AA1D4EAFF4E9FB37E23D68491D6F4';
const EDGE_UA = 'Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/143.0.3650.75 Safari/537.36 Edg/143.0.3650.75';

function getSecMsGecToken() {
  const unixSec = Math.floor(Date.now() / 1000);
  const intervals = BigInt(Math.floor((unixSec + 11644473600) / 300) * 300);
  const ticks = intervals * 10000000n;
  return createHash('sha256').update(`${ticks.toString()}${EDGE_TOKEN}`, 'ascii').digest('hex').toUpperCase();
}

function escapeXml(str) {
  return String(str || '')
    .replace(/&/g, '&amp;')
    .replace(/</g, '&lt;')
    .replace(/>/g, '&gt;')
    .replace(/"/g, '&quot;')
    .replace(/'/g, '&apos;');
}

function synthesizeEdgeOnce(text, voiceName, lang) {
  return new Promise((resolve, reject) => {
    const secMsGec = getSecMsGecToken();
    const wsUrl = `wss://api.msedgeservices.com/tts/cognitiveservices/websocket/v1?Ocp-Apim-Subscription-Key=${EDGE_TOKEN}&Sec-MS-GEC=${secMsGec}&Sec-MS-GEC-Version=1-143.0.3650.75`;

    const ws = new WebSocket(wsUrl, {
      headers: {
        Origin: 'chrome-extension://jdiccldimpdaibmpdkjnbmckianbfold',
        'User-Agent': EDGE_UA
      }
    });

    const chunks = [];
    let settled = false;
    const done = (err) => {
      if (settled) return;
      settled = true;
      clearTimeout(timer);
      try { ws.close(); } catch {}
      if (err) reject(err);
      else resolve(Buffer.concat(chunks));
    };

    const timer = setTimeout(() => done(new Error('tts_timeout')), 14000);

    ws.on('open', () => {
      const ts = new Date().toUTCString();
      const cfg = `X-Timestamp:${ts}\r\nContent-Type:application/json; charset=utf-8\r\nPath:speech.config\r\n\r\n{"context":{"synthesis":{"audio":{"metadataoptions":{"sentenceBoundaryEnabled":"false","wordBoundaryEnabled":"false"},"outputFormat":"audio-24khz-96kbitrate-mono-mp3"}}}}`;
      ws.send(cfg);

      const reqId = randomUUID().replace(/-/g, '');
      const ssml = `<speak version='1.0' xmlns='http://www.w3.org/2001/10/synthesis' xml:lang='${lang}'><voice name='${voiceName}'><prosody pitch='+0Hz' rate='+0%' volume='+0%'>${escapeXml(text)}</prosody></voice></speak>`;
      const msg = `X-RequestId:${reqId}\r\nContent-Type:application/ssml+xml\r\nX-Timestamp:${ts}\r\nPath:ssml\r\n\r\n${ssml}`;
      ws.send(msg);
    });

    ws.on('message', (data, isBinary) => {
      if (isBinary) {
        const buf = Buffer.isBuffer(data) ? data : Buffer.from(data);
        if (buf.length > 2) {
          const hdrLen = buf.readUInt16BE(0);
          const start = 2 + hdrLen;
          if (buf.length > start) chunks.push(buf.subarray(start));
        }
      } else {
        const txt = String(data || '');
        if (/Path:turn\.end/i.test(txt)) done(null);
      }
    });

    ws.on('error', (err) => done(err));
    ws.on('close', () => done(null));
  });
}

async function handleTts(request) {
  try {
    const url = new URL(request.url);
    let voiceId = url.searchParams.get('voice') || 'km_sreymom';
    let text = url.searchParams.get('text') || '';

    if (request.method === 'POST') {
      const body = await request.json().catch(() => null);
      if (body?.voice) voiceId = String(body.voice);
      if (body?.text) text = String(body.text);
    }

    const cleanText = String(text || '').replace(/[\x00-\x08\x0B\x0C\x0E-\x1F]/g, ' ').trim().slice(0, 1200);
    if (!cleanText) {
      return new Response('Missing text', { status: 400 });
    }

    const info = VOICE_MAP[voiceId] || VOICE_MAP.km_sreymom;
    const candidates = [info.voice, info.alt].filter(Boolean);

    for (const vName of candidates) {
      try {
        const audio = await synthesizeEdgeOnce(cleanText, vName, info.lang);
        if (audio && audio.length > 0) {
          return new Response(audio, {
            status: 200,
            headers: {
              'Content-Type': 'audio/mpeg',
              'Cache-Control': 'public, max-age=3600'
            }
          });
        }
      } catch (err) {
        console.error(`[api/tts] ${vName} failed:`, err?.message || err);
      }
    }

    return new Response('TTS synthesis failed', { status: 502 });
  } catch (err) {
    console.error('[api/tts] unexpected error:', err?.message || err);
    return new Response('TTS synthesis error', { status: 500 });
  }
}

export async function GET(request) {
  return handleTts(request);
}

export async function POST(request) {
  return handleTts(request);
}
