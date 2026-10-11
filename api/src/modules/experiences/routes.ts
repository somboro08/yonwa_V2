import { Hono } from 'hono';
import { z } from 'zod';
import { requireUser, type Variables } from '../../middleware';
import { ApiError } from '../../lib/errors';

export const experienceRoutes = new Hono<{ Variables: Variables }>();
const listQuery = z.object({ limit: z.coerce.number().int().min(1).max(50).default(20), offset: z.coerce.number().int().min(0).default(0), city: z.string().trim().max(100).optional(), category: z.string().trim().max(100).optional() });
experienceRoutes.get('/', async (c) => {
  const parsed = listQuery.safeParse(c.req.query());
  if (!parsed.success) throw new ApiError(400, 'VALIDATION_ERROR', 'Filtres invalides.');
  const { limit, offset, city, category } = parsed.data;
  const cityFilter = city ? `%${city.replace(/[%_,]/g, '')}%` : null;
  const categoryFilter = category ? `%${category.replace(/[%_,]/g, '')}%` : null;
  const data = await c.get('db')`select * from experiences where is_active = true and (${cityFilter}::text is null or city ilike ${cityFilter}) and (${categoryFilter}::text is null or category ilike ${categoryFilter}) order by created_at desc limit ${limit} offset ${offset}`;
  return c.json({ data, pagination: { limit, offset, hasMore: data.length === limit } });
});
experienceRoutes.get('/search', async (c) => {
  const q = (c.req.query('q') ?? '').trim().slice(0, 100);
  if (!q) return c.json({ data: [] });
  const term = `%${q.replace(/[%_,]/g, '')}%`;
  const data = await c.get('db')`select * from experiences where is_active=true and (title ilike ${term} or city ilike ${term} or category ilike ${term} or description ilike ${term}) order by rating desc,created_at desc limit 50`;
  return c.json({ data });
});
experienceRoutes.get('/mine', requireUser, async (c) => {
  const data = await c.get('db')`select * from experiences where guide_id=${c.get('user').id} order by created_at desc limit 100`;
  return c.json({ data });
});
experienceRoutes.get('/:id', async (c) => {
  const rows = await c.get('db')`select * from experiences where id = ${c.req.param('id')} and is_active = true limit 1`;
  if (!rows.length) throw new ApiError(404, 'EXPERIENCE_NOT_FOUND', 'Expérience introuvable.');
  return c.json({ data: rows[0] });
});

const experienceSchema = z.object({ title: z.string().trim().min(3).max(150), tagline: z.string().max(240).nullable().optional(), description: z.string().trim().min(20).max(10000), city: z.string().trim().min(2).max(100), category: z.string().trim().min(2).max(100), guide_name: z.string().max(150).nullable().optional(), images: z.array(z.string().url().max(1000)).max(20).default([]), videos: z.array(z.string().url().max(1000)).max(10).default([]), duration: z.string().max(100).nullable().optional(), group_size: z.string().max(100).nullable().optional(), price_fcfa: z.number().int().positive().max(100_000_000), latitude: z.number().min(-90).max(90).nullable().optional(), longitude: z.number().min(-180).max(180).nullable().optional(), allow_download: z.boolean().default(true) });
experienceRoutes.post('/', requireUser, async (c) => {
  const parsed = experienceSchema.safeParse(await c.req.json().catch(() => null));
  if (!parsed.success) throw new ApiError(400, 'VALIDATION_ERROR', 'Informations de l’expérience invalides.');
  const profile = await c.get('db')`select is_artisan from profiles where id=${c.get('user').id}`;
  if (profile[0]?.is_artisan !== true) throw new ApiError(403, 'ARTISAN_REQUIRED', 'Ton compte artisan doit être validé avant de publier.');
  const v = parsed.data;
  const rows = await c.get('db')`insert into experiences(title,tagline,description,city,category,guide_name,guide_id,images,videos,duration,group_size,price_fcfa,latitude,longitude,allow_download,is_active) values(${v.title},${v.tagline ?? null},${v.description},${v.city},${v.category},${v.guide_name ?? null},${c.get('user').id},${v.images},${v.videos},${v.duration ?? null},${v.group_size ?? null},${v.price_fcfa},${v.latitude ?? null},${v.longitude ?? null},${v.allow_download},true) returning *`;
  return c.json({ data: rows[0] }, 201);
});
experienceRoutes.patch('/:id', requireUser, async (c) => {
  const parsed = experienceSchema.partial().safeParse(await c.req.json().catch(() => null));
  if (!parsed.success || !Object.keys(parsed.data ?? {}).length) throw new ApiError(400, 'VALIDATION_ERROR', 'Modifications invalides.');
  const v = parsed.data;
  const rows = await c.get('db').begin(async (tx) => {
    const found = await tx`select id from experiences where id=${c.req.param('id')} and guide_id=${c.get('user').id} for update`;
    if (!found.length) throw new ApiError(404, 'EXPERIENCE_NOT_FOUND', 'Expérience introuvable.');
    return tx`update experiences set title=coalesce(${v.title ?? null},title),tagline=case when ${'tagline' in v} then ${v.tagline ?? null} else tagline end,description=coalesce(${v.description ?? null},description),city=coalesce(${v.city ?? null},city),category=coalesce(${v.category ?? null},category),guide_name=case when ${'guide_name' in v} then ${v.guide_name ?? null} else guide_name end,images=coalesce(${v.images ?? null},images),videos=coalesce(${v.videos ?? null},videos),duration=case when ${'duration' in v} then ${v.duration ?? null} else duration end,group_size=case when ${'group_size' in v} then ${v.group_size ?? null} else group_size end,price_fcfa=coalesce(${v.price_fcfa ?? null},price_fcfa),latitude=case when ${'latitude' in v} then ${v.latitude ?? null} else latitude end,longitude=case when ${'longitude' in v} then ${v.longitude ?? null} else longitude end,allow_download=coalesce(${v.allow_download ?? null},allow_download),updated_at=now() where id=${c.req.param('id')} returning *`;
  });
  return c.json({ data: rows[0] });
});
experienceRoutes.delete('/:id', requireUser, async (c) => {
  const rows = await c.get('db')`update experiences set is_active=false,updated_at=now() where id=${c.req.param('id')} and guide_id=${c.get('user').id} returning id`;
  if (!rows.length) throw new ApiError(404, 'EXPERIENCE_NOT_FOUND', 'Expérience introuvable.');
  return c.json({ success: true });
});
