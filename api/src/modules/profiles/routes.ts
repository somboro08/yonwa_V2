import { Hono } from 'hono';
import { z } from 'zod';
import { requireUser, type Variables } from '../../middleware';
import { ApiError } from '../../lib/errors';

export const profileRoutes = new Hono<{ Variables: Variables }>();
profileRoutes.get('/:id', async (c) => {
  const rows = await c.get('db')`select id,display_name,avatar_url,bio,is_artisan,created_at from profiles where id = ${c.req.param('id')} limit 1`;
  if (!rows.length) throw new ApiError(404, 'PROFILE_NOT_FOUND', 'Profil introuvable.');
  return c.json({ data: rows[0] });
});
profileRoutes.patch('/me', requireUser, async (c) => {
  const parsed = z.object({ display_name: z.string().trim().min(2).max(100).optional(), avatar_url: z.string().url().max(1000).nullable().optional(), phone: z.string().trim().max(40).nullable().optional(), bio: z.string().trim().max(1000).nullable().optional() }).refine((v) => Object.keys(v).length > 0).safeParse(await c.req.json().catch(() => null));
  if (!parsed.success) throw new ApiError(400, 'VALIDATION_ERROR', 'Profil invalide.');
  const values = parsed.data;
  const rows = await c.get('db')`update profiles set display_name=coalesce(${values.display_name ?? null},display_name), avatar_url=case when ${'avatar_url' in values} then ${values.avatar_url ?? null} else avatar_url end, phone=case when ${'phone' in values} then ${values.phone ?? null} else phone end, bio=case when ${'bio' in values} then ${values.bio ?? null} else bio end, updated_at=now() where id=${c.get('user').id} returning id,display_name,avatar_url,phone,bio,is_artisan`;
  if (!rows.length) throw new ApiError(404, 'PROFILE_NOT_FOUND', 'Profil introuvable.');
  return c.json({ data: rows[0] });
});
