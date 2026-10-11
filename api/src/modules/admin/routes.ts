import { Hono } from 'hono';
import { z } from 'zod';
import { requireUser, type Variables } from '../../middleware';
import { ApiError } from '../../lib/errors';
import { publicObjectUrl, signedDownload } from '../../lib/storage';

export const adminRoutes = new Hono<{ Variables: Variables }>();
adminRoutes.use('*', requireUser);
adminRoutes.use('*', async (c, next) => {
  const rows = await c.get('db')`select is_admin from profiles where id=${c.get('user').id} limit 1`;
  if (rows[0]?.is_admin !== true) throw new ApiError(403, 'ADMIN_REQUIRED', 'Accès réservé à l’administration.');
  await next();
});
adminRoutes.get('/artisan-applications', async (c) => {
  const status = c.req.query('status') || 'pending_review';
  const allowed = ['draft', 'pending_review', 'on_hold', 'approved', 'rejected'];
  if (!allowed.includes(status)) throw new ApiError(400, 'VALIDATION_ERROR', 'Filtre de statut invalide.');
  const data = await c.get('db')`select a.*,jsonb_build_object('id',p.id,'display_name',p.display_name,'email',p.email,'phone',p.phone,'avatar_url',p.avatar_url) as profiles from artisan_applications a left join profiles p on p.id=a.user_id where a.status=${status} order by a.submitted_at asc limit 100`;
  return c.json({ data });
});
adminRoutes.get('/artisan-applications/:id', async (c) => {
  const rows = await c.get('db')`select a.*,jsonb_build_object('id',p.id,'display_name',p.display_name,'email',p.email,'phone',p.phone,'avatar_url',p.avatar_url) as profiles from artisan_applications a left join profiles p on p.id=a.user_id where a.id=${c.req.param('id')} limit 1`;
  if (!rows.length) throw new ApiError(404, 'APPLICATION_NOT_FOUND', 'Candidature introuvable.');
  return c.json({ data: rows[0] });
});
adminRoutes.post('/artisan-applications/:id/review', async (c) => {
  const parsed = z.object({ status: z.enum(['on_hold', 'approved', 'rejected']), message: z.string().trim().min(1).max(4000) }).safeParse(await c.req.json().catch(() => null));
  if (!parsed.success) throw new ApiError(400, 'VALIDATION_ERROR', 'Décision ou message invalide.');
  const data = await c.get('db').begin(async (tx) => {
    const found = await tx`select * from artisan_applications where id=${c.req.param('id')} for update`;
    const application = found[0];
    if (!application || !['pending_review','on_hold'].includes(application.status)) throw new ApiError(409, 'APPLICATION_REVIEW_REJECTED', 'La candidature ne peut pas être examinée dans son état actuel.');
    const updated = await tx`update artisan_applications set status=${parsed.data.status},admin_message=${parsed.data.message},reviewed_by=${c.get('user').id},reviewed_at=now(),updated_at=now() where id=${application.id} returning *`;
    if (parsed.data.status === 'approved') await tx`update profiles set is_artisan=true where id=${application.user_id}`;
    await tx`insert into artisan_application_messages(application_id,sender_id,body) values(${application.id},${c.get('user').id},${parsed.data.message})`;
    await tx`insert into notifications(user_id,type,title,body,data,action_url) values(${application.user_id},'artisan_application',${parsed.data.status},${parsed.data.message},${JSON.stringify({ application_id: application.id,status: parsed.data.status })}::jsonb,${`/profile?application=${application.id}`})`;
    return updated[0];
  });
  return c.json({ data });
});

adminRoutes.get('/profiles', async (c) => {
  const limit = Math.min(200, Math.max(1, Number(c.req.query('limit') || 100)));
  const data = await c.get('db')`select id,display_name,email,phone,is_artisan,is_admin,created_at from profiles order by created_at desc limit ${limit}`;
  return c.json({ data });
});
adminRoutes.get('/experiences', async (c) => {
  const data = await c.get('db')`select e.*,p.display_name as artisan_display_name from experiences e left join profiles p on p.id=e.guide_id order by e.created_at desc limit 300`;
  return c.json({ data });
});
adminRoutes.patch('/experiences/:id/status', async (c) => {
  const parsed = z.object({ is_active: z.boolean() }).safeParse(await c.req.json().catch(() => null));
  if (!parsed.success) throw new ApiError(400, 'VALIDATION_ERROR', 'Statut invalide.');
  const rows = await c.get('db')`update experiences set is_active=${parsed.data.is_active},updated_at=now() where id=${c.req.param('id')} returning *`;
  if (!rows.length) throw new ApiError(404, 'EXPERIENCE_NOT_FOUND', 'Expérience introuvable.');
  return c.json({ data: rows[0] });
});
adminRoutes.get('/carousel', async (c) => c.json({ data: await c.get('db')`select * from carousel_slides order by sort_order` }));
adminRoutes.post('/carousel', async (c) => {
  const parsed = z.object({ title: z.string().max(180).optional(), subtitle: z.string().max(300).optional(), image_url: z.string().url().max(1200), action_url: z.string().max(1200).optional(), sort_order: z.number().int().min(0).max(10000).optional(), is_active: z.boolean().default(true) }).safeParse(await c.req.json().catch(() => null));
  if (!parsed.success) throw new ApiError(400, 'VALIDATION_ERROR', 'Diapositive invalide.');
  const v = parsed.data;
  const rows = await c.get('db')`insert into carousel_slides(title,subtitle,image_url,action_url,sort_order,is_active) values(${v.title ?? null},${v.subtitle ?? null},${v.image_url},${v.action_url ?? null},${v.sort_order ?? 0},${v.is_active}) returning *`;
  return c.json({ data: rows[0] }, 201);
});
adminRoutes.patch('/carousel/:id', async (c) => {
  const parsed = z.object({ title: z.string().max(180).nullable().optional(), subtitle: z.string().max(300).nullable().optional(), image_url: z.string().url().max(1200).optional(), action_url: z.string().max(1200).nullable().optional(), sort_order: z.number().int().min(0).max(10000).optional(), is_active: z.boolean().optional() }).safeParse(await c.req.json().catch(() => null));
  if (!parsed.success || !Object.keys(parsed.data ?? {}).length) throw new ApiError(400, 'VALIDATION_ERROR', 'Modifications invalides.');
  const v = parsed.data;
  const rows = await c.get('db')`update carousel_slides set title=case when ${'title' in v} then ${v.title ?? null} else title end,subtitle=case when ${'subtitle' in v} then ${v.subtitle ?? null} else subtitle end,image_url=coalesce(${v.image_url ?? null},image_url),action_url=case when ${'action_url' in v} then ${v.action_url ?? null} else action_url end,sort_order=coalesce(${v.sort_order ?? null},sort_order),is_active=coalesce(${v.is_active ?? null},is_active) where id=${c.req.param('id')} returning *`;
  if (!rows.length) throw new ApiError(404, 'SLIDE_NOT_FOUND', 'Diapositive introuvable.');
  return c.json({ data: rows[0] });
});
adminRoutes.delete('/carousel/:id', async (c) => {
  const rows = await c.get('db')`delete from carousel_slides where id=${c.req.param('id')} returning id`;
  if (!rows.length) throw new ApiError(404, 'SLIDE_NOT_FOUND', 'Diapositive introuvable.');
  return c.json({ success: true });
});
adminRoutes.get('/events', async (c) => c.json({ data: await c.get('db')`select e.*,coalesce(jsonb_agg(m order by m.order_index) filter(where m.id is not null),'[]'::jsonb) as event_media from events e left join event_media m on m.event_id=e.id group by e.id order by e.event_date` }));
adminRoutes.post('/events', async (c) => {
  const parsed = z.object({ title: z.string().trim().min(2).max(180), subtitle: z.string().max(300).optional(), description: z.string().max(10000).optional(), explanation: z.string().max(10000).optional(), city: z.string().max(120).optional(), poster_url: z.string().url().max(1200).optional(), event_date: z.string().datetime().nullable().optional(), is_active: z.boolean().default(true) }).safeParse(await c.req.json().catch(() => null));
  if (!parsed.success) throw new ApiError(400, 'VALIDATION_ERROR', 'Événement invalide.');
  const v = parsed.data;
  const rows = await c.get('db')`insert into events(title,subtitle,description,explanation,city,poster_url,event_date,is_active) values(${v.title},${v.subtitle ?? null},${v.description ?? null},${v.explanation ?? null},${v.city ?? null},${v.poster_url ?? null},${v.event_date ?? null},${v.is_active}) returning *`;
  return c.json({ data: rows[0] }, 201);
});
adminRoutes.post('/events/:id/media', async (c) => {
  const parsed = z.object({ path: z.string().min(1).max(1000), media_type: z.enum(['image','video']), title: z.string().max(180).optional(), year: z.number().int().min(1800).max(2200).optional(), order_index: z.number().int().min(0).max(10000).default(0) }).safeParse(await c.req.json().catch(() => null));
  if (!parsed.success) throw new ApiError(400, 'VALIDATION_ERROR', 'Média d’événement invalide.');
  const owner = await c.get('db')`select id from file_objects where object_key=${parsed.data.path} and owner_id=${c.get('user').id} and logical_bucket='event-media' and status='ready'`;
  if (!owner.length) throw new ApiError(403, 'MEDIA_NOT_READY', 'Le média n’a pas été téléversé ou validé.');
  const rows = await c.get('db')`insert into event_media(event_id,media_url,media_type,title,year,order_index) values(${c.req.param('id')},${await publicObjectUrl(parsed.data.path)},${parsed.data.media_type},${parsed.data.title ?? null},${parsed.data.year ?? null},${parsed.data.order_index}) returning *`;
  return c.json({ data: rows[0] }, 201);
});
adminRoutes.delete('/events/:eventId/media/:mediaId', async (c) => {
  const rows = await c.get('db')`delete from event_media where id=${c.req.param('mediaId')} and event_id=${c.req.param('eventId')} returning id`;
  if (!rows.length) throw new ApiError(404, 'MEDIA_NOT_FOUND', 'Média introuvable.');
  return c.json({ success: true });
});
adminRoutes.patch('/events/:id', async (c) => {
  const parsed = z.object({ title: z.string().trim().min(2).max(180).optional(), subtitle: z.string().max(300).nullable().optional(), description: z.string().max(10000).nullable().optional(), explanation: z.string().max(10000).nullable().optional(), city: z.string().max(120).nullable().optional(), poster_url: z.string().url().max(1200).nullable().optional(), event_date: z.string().datetime().nullable().optional(), is_active: z.boolean().optional() }).safeParse(await c.req.json().catch(() => null));
  if (!parsed.success || !Object.keys(parsed.data ?? {}).length) throw new ApiError(400, 'VALIDATION_ERROR', 'Modifications invalides.');
  const v = parsed.data;
  const rows = await c.get('db')`update events set title=coalesce(${v.title ?? null},title),subtitle=case when ${'subtitle' in v} then ${v.subtitle ?? null} else subtitle end,description=case when ${'description' in v} then ${v.description ?? null} else description end,explanation=case when ${'explanation' in v} then ${v.explanation ?? null} else explanation end,city=case when ${'city' in v} then ${v.city ?? null} else city end,poster_url=case when ${'poster_url' in v} then ${v.poster_url ?? null} else poster_url end,event_date=case when ${'event_date' in v} then ${v.event_date ?? null} else event_date end,is_active=coalesce(${v.is_active ?? null},is_active) where id=${c.req.param('id')} returning *`;
  if (!rows.length) throw new ApiError(404, 'EVENT_NOT_FOUND', 'Événement introuvable.');
  return c.json({ data: rows[0] });
});
adminRoutes.delete('/events/:id', async (c) => {
  const rows = await c.get('db')`delete from events where id=${c.req.param('id')} returning id`;
  if (!rows.length) throw new ApiError(404, 'EVENT_NOT_FOUND', 'Événement introuvable.');
  return c.json({ success: true });
});
adminRoutes.post('/artisan-applications/:id/files/:kind', async (c) => {
  const kind = c.req.param('kind');
  if (!['identity','media'].includes(kind)) throw new ApiError(404, 'FILE_NOT_FOUND', 'Fichier introuvable.');
  const parsed = z.object({ path: z.string().min(1).max(500) }).safeParse(await c.req.json().catch(() => null));
  if (!parsed.success) throw new ApiError(400, 'VALIDATION_ERROR', 'Chemin de fichier invalide.');
  const rows = await c.get('db')`select user_id,media_paths,identity_document_path from artisan_applications where id=${c.req.param('id')} limit 1`;
  const application = rows[0];
  const authorized = kind === 'identity' ? application?.identity_document_path === parsed.data.path : application?.media_paths?.includes(parsed.data.path);
  if (!authorized) throw new ApiError(404, 'FILE_NOT_FOUND', 'Fichier introuvable.');
  const ready = await c.get('db')`select status from file_objects where object_key=${parsed.data.path} and owner_id=${application.user_id} and logical_bucket='artisan-applications'`;
  if (ready[0]?.status !== 'ready') throw new ApiError(404, 'FILE_NOT_FOUND', 'Fichier introuvable.');
  return c.json({ url: await signedDownload(`artisan-applications/${application.user_id}/${parsed.data.path.split('/').pop()}`, 900), expires_in: 900 });
});
