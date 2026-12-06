// Talent Pool AI proxy (Supabase Edge Function).
// The OpenRouter key lives only in the Supabase secret OPENROUTER_API_KEY. It is never sent to the browser.
const MODEL = Deno.env.get('AI_MODEL') ?? 'google/gemini-3.8-flash';
const ALLOWED = [
  /^https:\/\/chembiteconnect-glitch\.github\.io$/,
  /^https:\/\/talent-pool-builder-supabase(-[a-z0-9-]+)?\.vercel\.app$/,
  /^http:\/\/(localhost|127\.0\.0\.1)(:\d+)?$/,
];
const MAX_PROMPT = 60000;

function cors(origin: string) {
  return {
    'Access-Control-Allow-Origin': origin,
    'Access-Control-Allow-Headers': 'authorization, apikey, content-type, x-client-info',
    'Access-Control-Allow-Methods': 'POST, OPTIONS',
    'Vary': 'Origin',
  };
}
const reply = (body: unknown, status: number, h: Record<string, string>) =>
  new Response(JSON.stringify(body), { status, headers: { ...h, 'Content-Type': 'application/json' } });

Deno.serve(async (req) => {
  const origin = req.headers.get('origin') ?? '';
  if (!ALLOWED.some((r) => r.test(origin))) return new Response('Forbidden', { status: 403 });
  const h = cors(origin);
  if (req.method === 'OPTIONS') return new Response(null, { status: 204, headers: h });
  if (req.method !== 'POST') return reply({ error: 'POST only' }, 405, h);

  const key = Deno.env.get('OPENROUTER_API_KEY');
  if (!key) return reply({ error: 'AI is not configured on the server' }, 500, h);

  let body: { prompt?: unknown; json?: unknown };
  try { body = await req.json(); } catch { return reply({ error: 'Invalid request' }, 400, h); }
  const prompt = typeof body.prompt === 'string' ? body.prompt : '';
  if (!prompt.trim()) return reply({ error: 'Empty prompt' }, 400, h);
  if (prompt.length > MAX_PROMPT) return reply({ error: 'Text is too long for AI (limit 60,000 characters)' }, 413, h);

  const system = body.json
    ? 'You assist recruiters. Reply with valid JSON only: no prose, no markdown fences.'
    : 'You assist recruiters. Be accurate, concise and professional. Never invent facts about candidates.';

  const r = await fetch('https://openrouter.ai/api/v1/chat/completions', {
    method: 'POST',
    headers: {
      'Authorization': `Bearer ${key}`,
      'Content-Type': 'application/json',
      'X-Title': 'Talent Pool',
    },
    body: JSON.stringify({
      model: MODEL,
      max_tokens: 2500,
      temperature: 0.2,
      messages: [{ role: 'system', content: system }, { role: 'user', content: prompt }],
    }),
  });
  const data = await r.json().catch(() => ({}));
  if (!r.ok) return reply({ error: data?.error?.message ?? `AI service error ${r.status}` }, 502, h);
  const text = data?.choices?.[0]?.message?.content ?? '';
  return reply({ text, model: data?.model ?? MODEL }, 200, h);
});
