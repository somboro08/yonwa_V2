import { Hono } from 'hono';
import { z } from 'zod';
import { config } from '../../config';
import { ApiError } from '../../lib/errors';
import { perUserRateLimit, requireUser, type Variables } from '../../middleware';

type CatalogExperience = { id: string; title: string; tagline: string | null; description: string | null; city: string; category: string; guide_name: string | null; duration: string | null; price_fcfa: number };
type ChatTurn = { role: 'user' | 'assistant'; content: string };
export const aiRoutes = new Hono<{ Variables: Variables }>();

const inputSchema = z.object({ message: z.string().trim().min(1).max(4000), context: z.string().max(2000).optional(), history: z.array(z.object({ role: z.enum(['user', 'assistant']), content: z.string().max(3000) })).max(20).optional() });

aiRoutes.post('/griot', requireUser, perUserRateLimit(10), async (c) => {
  const parsed = inputSchema.safeParse(await c.req.json().catch(() => null));
  if (!parsed.success) throw new ApiError(400, 'AI_REQUEST_INVALID', 'Écris une question de 1 à 4 000 caractères.');
  const profileRows = await c.get('db')`select display_name,is_artisan from profiles where id=${c.get('user').id} limit 1`;
  const data = await c.get('db')`select id,title,tagline,description,city,category,guide_name,duration,price_fcfa from experiences where is_active=true order by created_at desc limit 250`;
  const profile = profileRows[0];
  const catalog = data as unknown as CatalogExperience[];
  const matches = rankCatalog(parsed.data.message, catalog).slice(0, 12);
  const validIds = new Set(matches.map((item) => item.id));
  const name = profile?.display_name || c.get('user').metadata.display_name || 'Voyageur';
  const context = parsed.data.context ? `Contexte d’expérience consultée: ${parsed.data.context}` : '';
  const system = `Tu es Griot, l'agent de Yonwa, une plateforme béninoise d'expériences culturelles. Réponds en français, avec chaleur et concision. Aide à clarifier le besoin et utilise uniquement les offres vérifiées du catalogue ci-dessous pour les prix, villes, artisans ou recommandations. N'invente aucune disponibilité et ne prétends pas réserver ou contacter quelqu'un. Recommande au plus quatre offres en choisissant leurs ID exacts. Retourne uniquement un JSON: {"message":"texte de réponse","experienceIds":["id réel"]}. Si aucune offre ne convient, demande une précision et renvoie une liste vide. Profil: ${name}; artisan: ${profile?.is_artisan === true ? 'oui' : 'non'}. ${context}\nCatalogue actuel:\n${JSON.stringify(matches.map(({ id, title, city, category, guide_name, duration, price_fcfa, tagline }) => ({ id, title, city, category, guide: guide_name, duration, priceFcfa: price_fcfa, tagline })))}`;
  const history: ChatTurn[] = (parsed.data.history ?? []).slice(-12).map((turn) => ({ ...turn, content: turn.content.slice(0, 2000) }));
  const failures: string[] = [];
  if (config.MISTRAL_API_KEY) {
    try {
      const response = await fetch('https://api.mistral.ai/v1/chat/completions', { method: 'POST', headers: { 'Content-Type': 'application/json', Authorization: `Bearer ${config.MISTRAL_API_KEY}` }, body: JSON.stringify({ model: 'mistral-small-latest', messages: [{ role: 'system', content: system }, ...history, { role: 'user', content: parsed.data.message }], max_tokens: 900, temperature: 0.3 }), signal: AbortSignal.timeout(20_000) });
      if (!response.ok) { failures.push(providerFailure('mistral', response.status, await response.text())); }
      else {
        const json = await response.json() as { choices?: { message?: { content?: string } }[] };
        const result = normalizeAnswer(json.choices?.[0]?.message?.content ?? '', validIds);
        if (result) return c.json({ ...result, provider: 'Mistral' });
        failures.push('AI_EMPTY_RESPONSE');
      }
    } catch { failures.push('MISTRAL_UNAVAILABLE'); }
  }
  if (config.GEMINI_API_KEY) {
    try {
      const response = await fetch('https://generativelanguage.googleapis.com/v1beta/models/gemini-2.5-flash:generateContent', { method: 'POST', headers: { 'Content-Type': 'application/json', 'x-goog-api-key': config.GEMINI_API_KEY }, body: JSON.stringify({ systemInstruction: { parts: [{ text: system }] }, contents: [...history.map((item) => ({ role: item.role === 'assistant' ? 'model' : 'user', parts: [{ text: item.content }] })), { role: 'user', parts: [{ text: parsed.data.message }] }], generationConfig: { maxOutputTokens: 900, temperature: 0.3 } }), signal: AbortSignal.timeout(20_000) });
      if (!response.ok) failures.push(providerFailure('gemini', response.status, await response.text()));
      else {
        const json = await response.json() as { candidates?: { content?: { parts?: { text?: string }[] } }[] };
        const result = normalizeAnswer(json.candidates?.[0]?.content?.parts?.map((part) => part.text ?? '').join('') ?? '', validIds);
        if (result) return c.json({ ...result, provider: 'Gemini' });
        failures.push('AI_EMPTY_RESPONSE');
      }
    } catch { failures.push('GEMINI_UNAVAILABLE'); }
  }
  if (!config.GEMINI_API_KEY && !config.MISTRAL_API_KEY) throw new ApiError(503, 'AI_CONFIG_MISSING', 'Aucune clé fournisseur IA n’est configurée.');
  if (failures.length > 0 && failures.every((failure) => failure === 'AI_QUOTA_EXCEEDED')) throw new ApiError(429, 'AI_QUOTA_EXCEEDED', 'Le quota des fournisseurs IA est atteint.');
  if (failures.some((failure) => failure === 'AI_INVALID_API_KEY')) throw new ApiError(502, 'AI_INVALID_API_KEY', 'Une clé fournisseur IA est invalide ou non autorisée.');
  if (failures.some((failure) => failure === 'AI_MODEL_UNAVAILABLE')) throw new ApiError(502, 'AI_MODEL_UNAVAILABLE', 'Un modèle IA configuré est introuvable ou inaccessible.');
  throw new ApiError(502, 'AI_PROVIDER_UNAVAILABLE', 'Les fournisseurs IA n’ont pas pu traiter la demande.');
});

function rankCatalog(query: string, catalog: CatalogExperience[]) {
  const normalized = query.toLocaleLowerCase('fr').normalize('NFD').replace(/[\u0300-\u036f]/g, '');
  const words = normalized.split(/[^\p{L}\p{N}]+/u).filter((word) => word.length > 2);
  return catalog.map((item) => {
    const text = `${item.title} ${item.tagline ?? ''} ${item.description ?? ''} ${item.city} ${item.category} ${item.guide_name ?? ''}`.toLocaleLowerCase('fr').normalize('NFD').replace(/[\u0300-\u036f]/g, '');
    const score = words.reduce((sum, word) => sum + (text.includes(word) ? 1 : 0), 0);
    return { item, score };
  }).filter(({ score }) => !words.length || score).sort((a, b) => b.score - a.score || a.item.price_fcfa - b.item.price_fcfa).map(({ item }) => item);
}

function normalizeAnswer(raw: string, validIds: Set<string>) {
  const text = raw.replace(/^```(?:json)?\s*/i, '').replace(/\s*```$/, '').trim();
  const match = text.match(/\{[\s\S]*\}/);
  if (!match) return null;
  try {
    const parsed = JSON.parse(match[0]) as { message?: unknown; experienceIds?: unknown };
    if (typeof parsed.message !== 'string' || !parsed.message.trim()) return null;
    const ids = Array.isArray(parsed.experienceIds) ? parsed.experienceIds.filter((id): id is string => typeof id === 'string' && validIds.has(id)).slice(0, 4) : [];
    return { message: parsed.message.slice(0, 5000), experienceIds: ids };
  } catch { return { message: text.slice(0, 5000), experienceIds: [] }; }
}

function providerFailure(provider: string, status: number, body: string) {
  const text = body.toLowerCase();
  if (status === 429 || status === 402 || text.includes('quota') || text.includes('resource_exhausted') || text.includes('insufficient_quota')) return 'AI_QUOTA_EXCEEDED';
  if (status === 401 || status === 403 || text.includes('api key not valid') || text.includes('unauthorized')) return 'AI_INVALID_API_KEY';
  if (status === 404 || text.includes('model not found')) return 'AI_MODEL_UNAVAILABLE';
  console.error('AI provider failure', { provider, status });
  return `${provider.toUpperCase()}_HTTP_${status}`;
}
