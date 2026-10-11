import { createMiddleware } from 'hono/factory';
import type { Context } from 'hono';
import { config } from './config';
import { ApiError } from './lib/errors';
import { verifyAccessToken, type AuthUser } from './lib/auth';
import { db, type Database } from './lib/database';

export type Variables = { requestId: string; user: AuthUser; accessToken: string; db: Database };

export const requestContext = createMiddleware<{ Variables: Variables }>(async (c, next) => {
  c.set('requestId', c.req.header('x-request-id')?.slice(0, 100) || crypto.randomUUID());
  c.header('X-Request-Id', c.get('requestId'));
  c.header('X-Content-Type-Options', 'nosniff');
  c.header('X-Frame-Options', 'DENY');
  c.header('Referrer-Policy', 'no-referrer');
  c.header('Cache-Control', 'no-store');
  await next();
});

export const originGuard = createMiddleware(async (c, next) => {
  const origin = c.req.header('origin');
  if (origin && config.NODE_ENV === 'production' && !config.allowedOrigins.has(origin)) {
    throw new ApiError(403, 'ORIGIN_FORBIDDEN', 'Origine non autorisée.');
  }
  await next();
});

const buckets = new Map<string, { count: number; expires: number }>();
export const rateLimit = createMiddleware(async (c, next) => {
  const now = Date.now();
  // Forwarding headers are client-controlled unless a trusted edge proxy
  // overwrites them. Do not let callers rotate their own limit key.
  const forwarded = config.TRUST_PROXY_HEADERS
    ? (c.req.header('cf-connecting-ip') || c.req.header('x-forwarded-for')?.split(',')[0]?.trim())
    : undefined;
  const bearer = /^Bearer\s+(.+)$/i.exec(c.req.header('authorization') || '')?.[1];
  const tokenFingerprint = bearer
    ? Array.from(new Uint8Array(await crypto.subtle.digest('SHA-256', new TextEncoder().encode(bearer))))
        .slice(0, 12).map((byte) => byte.toString(16).padStart(2, '0')).join('')
    : 'anonymous';
  const key = `${forwarded || tokenFingerprint}:${c.req.path}`;
  const entry = buckets.get(key);
  if (!entry || entry.expires <= now) buckets.set(key, { count: 1, expires: now + config.RATE_LIMIT_WINDOW_MS });
  else if (++entry.count > config.RATE_LIMIT_MAX) {
    c.header('Retry-After', String(Math.max(1, Math.ceil((entry.expires - now) / 1000))));
    throw new ApiError(429, 'RATE_LIMITED', 'Trop de requêtes. Réessaie dans un instant.');
  }
  if (buckets.size > 10_000) for (const [k, v] of buckets) if (v.expires <= now) buckets.delete(k);
  await next();
});

export function perUserRateLimit(max: number, windowMs = 60_000) {
  return createMiddleware<{ Variables: Variables }>(async (c, next) => {
    const now = Date.now();
    const key = `user:${c.get('user').id}:${c.req.path}`;
    const entry = buckets.get(key);
    if (!entry || entry.expires <= now) buckets.set(key, { count: 1, expires: now + windowMs });
    else if (++entry.count > max) {
      c.header('Retry-After', String(Math.max(1, Math.ceil((entry.expires - now) / 1000))));
      throw new ApiError(429, 'RATE_LIMITED', 'Trop de requêtes. Réessaie dans un instant.');
    }
    await next();
  });
}

export async function requireUser(c: Context<{ Variables: Variables }>, next: () => Promise<void>) {
  const header = c.req.header('authorization') || '';
  const match = /^Bearer\s+([\w.-]+)$/i.exec(header);
  if (!match) throw new ApiError(401, 'AUTH_REQUIRED', 'Authentification requise.');
  const user = await verifyAccessToken(match[1]);
  if (!user) throw new ApiError(401, 'AUTH_INVALID', 'Session invalide ou expirée.');
  c.set('user', user);
  c.set('accessToken', match[1]);
  c.set('db', db);
  await next();
}

export function corsOrigin(origin?: string) {
  if (!origin) return undefined;
  if (config.NODE_ENV !== 'production' && config.allowedOrigins.size === 0) return origin;
  return config.allowedOrigins.has(origin) ? origin : undefined;
}
