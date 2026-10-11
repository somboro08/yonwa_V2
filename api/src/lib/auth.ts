import { createRemoteJWKSet, jwtVerify, type JWTPayload } from 'jose';
import { config } from '../config';
import { ApiError } from './errors';

export type AuthUser = {
  id: string;
  email: string | null;
  metadata: Record<string, unknown>;
  claims: JWTPayload;
};

const remoteJwks = config.AUTH_JWKS_URL ? createRemoteJWKSet(new URL(config.AUTH_JWKS_URL)) : null;
const secret = config.JWT_SECRET ? new TextEncoder().encode(config.JWT_SECRET) : null;

export async function verifyAccessToken(token: string): Promise<AuthUser | null> {
  try {
    const options = {
      ...(config.AUTH_ISSUER ? { issuer: config.AUTH_ISSUER } : {}),
      audience: config.AUTH_AUDIENCE,
      algorithms: secret ? ['HS256'] : undefined,
    };
    const { payload } = await jwtVerify(token, secret ?? remoteJwks!, options);
    if (typeof payload.sub !== 'string' || !/^[0-9a-f-]{36}$/i.test(payload.sub)) return null;
    const metadata = payload.user_metadata && typeof payload.user_metadata === 'object' ? payload.user_metadata as Record<string, unknown> : {};
    return { id: payload.sub, email: typeof payload.email === 'string' ? payload.email : null, metadata, claims: payload };
  } catch {
    return null;
  }
}

export async function requirePrincipal(token: string) {
  const user = await verifyAccessToken(token);
  if (!user) throw new ApiError(401, 'AUTH_INVALID', 'Session invalide ou expirée.');
  return user;
}
