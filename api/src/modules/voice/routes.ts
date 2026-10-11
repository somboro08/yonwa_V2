import { Hono } from 'hono';
import { requireUser, type Variables } from '../../middleware';
import { config } from '../../config';
import { ApiError } from '../../lib/errors';

export const voiceRoutes = new Hono<{ Variables: Variables }>();
voiceRoutes.post('/deepgram-token', requireUser, async (c) => {
  if (!config.DEEPGRAM_API_KEY) throw new ApiError(503, 'VOICE_NOT_CONFIGURED', 'Le service vocal est indisponible.');
  const response = await fetch('https://api.deepgram.com/v1/auth/grant', { method: 'POST', headers: { Authorization: `Token ${config.DEEPGRAM_API_KEY}`, 'Content-Type': 'application/json' }, body: JSON.stringify({ ttl_seconds: 60 }), signal: AbortSignal.timeout(8_000) }).catch(() => null);
  if (!response?.ok) throw new ApiError(502, 'VOICE_PROVIDER_UNAVAILABLE', 'Le service vocal est temporairement indisponible.');
  const body = await response.json() as { access_token?: unknown; expires_in?: unknown };
  if (typeof body.access_token !== 'string') throw new ApiError(502, 'VOICE_PROVIDER_INVALID_RESPONSE', 'Réponse invalide du service vocal.');
  return c.json({ access_token: body.access_token, expires_in: body.expires_in });
});
