import { Hono } from 'hono';
import { z } from 'zod';
import { requireUser, type Variables } from '../../middleware';
import { ApiError } from '../../lib/errors';

export const immersiveRoutes = new Hono<{ Variables: Variables }>();
immersiveRoutes.get('/', async (c) => {
  const limit = Math.min(50, Math.max(1, Number(c.req.query('limit') || 20)));
  const data = await c.get('db')`select i.*,jsonb_build_object('id',p.id,'display_name',p.display_name,'avatar_url',p.avatar_url) as profiles from immersive_contents i join profiles p on p.id=i.artisan_id where i.is_active=true order by i.created_at desc limit ${limit}`;
  return c.json({ data });
});
immersiveRoutes.post('/:id/view', requireUser, async (c) => {
  const rows = await c.get('db')`update immersive_contents set view_count=view_count+1,updated_at=now() where id=${c.req.param('id')} and is_active=true returning id`;
  if (!rows.length) throw new ApiError(404, 'CONTENT_NOT_FOUND', 'Contenu introuvable.');
  return c.json({ success: true });
});
immersiveRoutes.get('/:id/comments', async (c) => {
  const data = await c.get('db')`select cm.*,jsonb_build_object('id',p.id,'display_name',p.display_name,'avatar_url',p.avatar_url) as profiles from immersive_content_comments cm join profiles p on p.id=cm.user_id where cm.content_id=${c.req.param('id')} order by cm.created_at asc limit 100`;
  return c.json({ data });
});
immersiveRoutes.post('/:id/comments', requireUser, async (c) => {
  const parsed = z.object({ body: z.string().trim().min(1).max(2000), parent_id: z.string().uuid().nullable().optional() }).safeParse(await c.req.json().catch(() => null));
  if (!parsed.success) throw new ApiError(400, 'VALIDATION_ERROR', 'Commentaire invalide.');
  const rows = await c.get('db').begin(async (tx) => {
    const inserted = await tx`insert into immersive_content_comments(content_id,user_id,body,parent_id) select i.id,${c.get('user').id},${parsed.data.body},${parsed.data.parent_id ?? null} from immersive_contents i where i.id=${c.req.param('id')} and i.is_active=true and (${parsed.data.parent_id ?? null}::uuid is null or exists(select 1 from immersive_content_comments parent where parent.id=${parsed.data.parent_id ?? null} and parent.content_id=i.id)) returning *`;
    if (inserted.length) await tx`update immersive_contents set comment_count=comment_count+1,updated_at=now() where id=${c.req.param('id')}`;
    return inserted;
  });
  if (!rows.length) throw new ApiError(403, 'COMMENT_FORBIDDEN', 'Commentaire impossible pour ce contenu.');
  return c.json({ data: rows[0] }, 201);
});
immersiveRoutes.post('/:id/comments/:commentId/likes/toggle', requireUser, async (c) => {
  const active = await c.get('db').begin(async (tx) => {
    const removed = await tx`delete from immersive_comment_likes l using immersive_content_comments cm where l.comment_id=cm.id and cm.content_id=${c.req.param('id')} and cm.id=${c.req.param('commentId')} and l.user_id=${c.get('user').id} returning l.comment_id`;
    if (removed.length) {
      await tx`update immersive_content_comments set like_count=greatest(0,like_count-1) where id=${c.req.param('commentId')}`;
      return false;
    }
    const inserted = await tx`insert into immersive_comment_likes(comment_id,user_id) select cm.id,${c.get('user').id} from immersive_content_comments cm where cm.id=${c.req.param('commentId')} and cm.content_id=${c.req.param('id')} on conflict do nothing returning comment_id`;
    if (!inserted.length) throw new ApiError(404, 'COMMENT_NOT_FOUND', 'Commentaire introuvable.');
    await tx`update immersive_content_comments set like_count=like_count+1 where id=${c.req.param('commentId')}`;
    return true;
  });
  return c.json({ active });
});
immersiveRoutes.post('/', requireUser, async (c) => {
  const parsed = z.object({ experience_id: z.string().uuid().nullable().optional(), title: z.string().trim().min(2).max(180), description: z.string().max(3000).optional(), media_url: z.string().url().max(1200), media_type: z.enum(['image','video']), thumbnail_url: z.string().url().max(1200).nullable().optional(), duration_seconds: z.number().int().positive().max(3600).nullable().optional(), allow_download: z.boolean().default(false) }).safeParse(await c.req.json().catch(() => null));
  if (!parsed.success) throw new ApiError(400, 'VALIDATION_ERROR', 'Informations du Reel invalides.');
  const artisan = await c.get('db')`select is_artisan from profiles where id=${c.get('user').id}`;
  if (artisan[0]?.is_artisan !== true) throw new ApiError(403, 'ARTISAN_REQUIRED', 'La publication de Reels est réservée aux artisans validés.');
  const v = parsed.data;
  if (!v.media_url.includes(`/${c.get('user').id}/`)) throw new ApiError(400, 'MEDIA_OWNERSHIP_INVALID', 'Le média ne semble pas appartenir à ton espace.');
  const rows = await c.get('db')`insert into immersive_contents(artisan_id,experience_id,title,description,media_url,media_type,thumbnail_url,duration_seconds,allow_download) values(${c.get('user').id},${v.experience_id ?? null},${v.title},${v.description ?? null},${v.media_url},${v.media_type},${v.thumbnail_url ?? null},${v.duration_seconds ?? null},${v.allow_download}) returning *`;
  return c.json({ data: rows[0] }, 201);
});
immersiveRoutes.patch('/:id', requireUser, async (c) => {
  const parsed = z.object({
    experience_id: z.string().uuid().nullable().optional(),
    title: z.string().trim().min(2).max(180).optional(),
    description: z.string().max(3000).nullable().optional(),
    media_url: z.string().url().max(1200).optional(),
    media_type: z.enum(['image','video']).optional(),
    thumbnail_url: z.string().url().max(1200).nullable().optional(),
    duration_seconds: z.number().int().positive().max(3600).nullable().optional(),
    allow_download: z.boolean().optional(),
  }).strict().refine((value) => Object.keys(value).length > 0, 'Au moins un champ est requis.')
    .safeParse(await c.req.json().catch(() => null));
  if (!parsed.success) throw new ApiError(400, 'VALIDATION_ERROR', 'Informations du Reel invalides.');
  if (parsed.data.media_url && !parsed.data.media_url.includes(`/${c.get('user').id}/`)) throw new ApiError(400, 'MEDIA_OWNERSHIP_INVALID', 'Le média ne semble pas appartenir à ton espace.');
  const v = parsed.data;
  const rows = await c.get('db')`update immersive_contents set
    experience_id=case when ${v.experience_id !== undefined} then ${v.experience_id ?? null} else experience_id end,
    title=coalesce(${v.title ?? null},title), description=case when ${v.description !== undefined} then ${v.description ?? null} else description end,
    media_url=coalesce(${v.media_url ?? null},media_url), media_type=coalesce(${v.media_type ?? null},media_type),
    thumbnail_url=case when ${v.thumbnail_url !== undefined} then ${v.thumbnail_url ?? null} else thumbnail_url end,
    duration_seconds=case when ${v.duration_seconds !== undefined} then ${v.duration_seconds ?? null} else duration_seconds end,
    allow_download=coalesce(${v.allow_download ?? null},allow_download),updated_at=now()
    where id=${c.req.param('id')} and artisan_id=${c.get('user').id} and is_active=true returning *`;
  if (!rows.length) throw new ApiError(404, 'CONTENT_NOT_FOUND', 'Contenu introuvable.');
  return c.json({ data: rows[0] });
});
for (const [kind, table, key] of [['reactions','immersive_content_reactions','content_id'],['saves','immersive_content_saves','content_id']] as const) {
  immersiveRoutes.post(`/:id/${kind}/toggle`, requireUser, async (c) => {
    const active = await c.get('db').begin(async (tx) => {
      const found = await tx.unsafe(`delete from ${table} where ${key}=$1 and user_id=$2 returning ${key}`, [c.req.param('id'), c.get('user').id]);
      if (found.length) {
        const column = kind === 'reactions' ? 'reaction_count' : 'saved_count';
        await tx.unsafe(`update immersive_contents set ${column}=greatest(0,${column}-1) where id=$1`, [c.req.param('id')]);
        return false;
      }
      const inserted = await tx.unsafe(`insert into ${table}(${key},user_id) values($1,$2) on conflict do nothing returning ${key}`, [c.req.param('id'), c.get('user').id]);
      if (!inserted.length) return false;
      const column = kind === 'reactions' ? 'reaction_count' : 'saved_count';
      await tx.unsafe(`update immersive_contents set ${column}=${column}+1 where id=$1`, [c.req.param('id')]);
      return true;
    });
    return c.json({ active });
  });
}
immersiveRoutes.delete('/:id', requireUser, async (c) => {
  const rows = await c.get('db')`update immersive_contents set is_active=false,updated_at=now() where id=${c.req.param('id')} and artisan_id=${c.get('user').id} returning id`;
  if (!rows.length) throw new ApiError(404, 'CONTENT_NOT_FOUND', 'Contenu introuvable.');
  return c.json({ success: true });
});
