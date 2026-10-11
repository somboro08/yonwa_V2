import { z } from 'zod';

const schema = z.object({
  NODE_ENV: z.enum(['development', 'test', 'production']).default('development'),
  HOST: z.string().default('0.0.0.0'),
  PORT: z.coerce.number().int().min(1).max(65535).default(8787),
  DATABASE_URL: z.string().min(1),
  PG_SSLMODE: z.enum(['disable', 'require', 'verify-full']).default('require'),
  AUTH_JWKS_URL: z.string().url().optional().or(z.literal('')),
  AUTH_ISSUER: z.string().url().optional().or(z.literal('')),
  AUTH_AUDIENCE: z.string().default('authenticated'),
  JWT_SECRET: z.string().optional().default(''),
  ALLOWED_ORIGINS: z.string().default(''),
  TRUST_PROXY_HEADERS: z.enum(['true', 'false']).default('false').transform((value) => value === 'true'),
  DEEPGRAM_API_KEY: z.string().optional().default(''),
  GEMINI_API_KEY: z.string().optional().default(''),
  MISTRAL_API_KEY: z.string().optional().default(''),
  KKIAPAY_PRIVATE_KEY: z.string().optional().default(''),
  S3_ENDPOINT: z.string().url().optional().or(z.literal('')),
  S3_REGION: z.string().default('auto'),
  S3_PUBLIC_BUCKET: z.string().optional().default(''),
  S3_PRIVATE_BUCKET: z.string().optional().default(''),
  S3_ACCESS_KEY_ID: z.string().optional().default(''),
  S3_SECRET_ACCESS_KEY: z.string().optional().default(''),
  S3_PUBLIC_BASE_URL: z.string().url().optional().or(z.literal('')),
  RATE_LIMIT_WINDOW_MS: z.coerce.number().int().positive().default(60_000),
  RATE_LIMIT_MAX: z.coerce.number().int().positive().default(120),
}).superRefine((env, ctx) => {
  if (!env.JWT_SECRET && !env.AUTH_JWKS_URL) ctx.addIssue({ code: 'custom', message: 'Configure JWT_SECRET ou AUTH_JWKS_URL.' });
  if (env.JWT_SECRET && env.JWT_SECRET.length < 32) ctx.addIssue({ code: 'custom', path: ['JWT_SECRET'], message: 'JWT_SECRET doit contenir au moins 32 caractères.' });
  const storageValues = [env.S3_PUBLIC_BUCKET, env.S3_PRIVATE_BUCKET, env.S3_ACCESS_KEY_ID, env.S3_SECRET_ACCESS_KEY, env.S3_ENDPOINT];
  if (storageValues.some(Boolean) && !storageValues.every(Boolean)) ctx.addIssue({ code: 'custom', message: 'S3 exige des buckets public/privé distincts, endpoint, access key et secret.' });
  if (env.S3_PUBLIC_BUCKET && env.S3_PUBLIC_BUCKET === env.S3_PRIVATE_BUCKET) ctx.addIssue({ code: 'custom', path: ['S3_PRIVATE_BUCKET'], message: 'Le bucket privé doit être distinct du bucket public.' });
  if (env.NODE_ENV === 'production') {
    if (!env.AUTH_ISSUER) ctx.addIssue({ code: 'custom', path: ['AUTH_ISSUER'], message: 'AUTH_ISSUER est obligatoire en production.' });
    if (!env.ALLOWED_ORIGINS.trim()) ctx.addIssue({ code: 'custom', path: ['ALLOWED_ORIGINS'], message: 'Configure les origines web autorisées en production.' });
    if (env.PG_SSLMODE === 'disable') ctx.addIssue({ code: 'custom', path: ['PG_SSLMODE'], message: 'TLS PostgreSQL est obligatoire en production.' });
    if (env.S3_ENDPOINT && !env.S3_ENDPOINT.startsWith('https://')) ctx.addIssue({ code: 'custom', path: ['S3_ENDPOINT'], message: 'S3_ENDPOINT doit utiliser HTTPS en production.' });
    if (!env.S3_PUBLIC_BASE_URL || !env.S3_PUBLIC_BASE_URL.startsWith('https://')) ctx.addIssue({ code: 'custom', path: ['S3_PUBLIC_BASE_URL'], message: 'Une URL publique HTTPS est requise en production.' });
    if (!env.S3_PUBLIC_BUCKET || !env.S3_PRIVATE_BUCKET) ctx.addIssue({ code: 'custom', path: ['S3_PUBLIC_BUCKET'], message: 'Configure les espaces S3 public et privé en production.' });
  }
});

const parsed = schema.safeParse(Bun.env);
if (!parsed.success) {
  console.error('Configuration API invalide:', parsed.error.issues.map((i) => `${i.path.join('.')}: ${i.message}`).join('; '));
  throw new Error('Configuration API invalide. Vérifie api/.env.');
}

export const config = {
  ...parsed.data,
  allowedOrigins: new Set(parsed.data.ALLOWED_ORIGINS.split(',').map((x) => x.trim()).filter(Boolean)),
  s3Configured: Boolean(parsed.data.S3_PUBLIC_BUCKET && parsed.data.S3_PRIVATE_BUCKET && parsed.data.S3_ACCESS_KEY_ID && parsed.data.S3_SECRET_ACCESS_KEY && parsed.data.S3_ENDPOINT),
};
