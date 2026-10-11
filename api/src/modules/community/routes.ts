import { Hono } from 'hono';
import { z } from 'zod';
import { requireUser, type Variables } from '../../middleware';
import { ApiError } from '../../lib/errors';
import { streamSSE } from 'hono/streaming';
import { db } from '../../lib/database';

export const communityRoutes = new Hono<{ Variables: Variables }>();
const notificationEvents = new EventTarget();
let notificationListener: Promise<unknown> | null = null;

communityRoutes.get('/experiences/:id/reviews', async (c) => {
  const data = await c.get('db')`select r.*,jsonb_build_object('id',p.id,'display_name',p.display_name,'avatar_url',p.avatar_url) as profiles from reviews r join profiles p on p.id=r.user_id where r.experience_id=${c.req.param('id')} order by r.created_at desc limit 100`;
  return c.json({ data });
});
communityRoutes.post('/experiences/:id/reviews', requireUser, async (c) => {
  const parsed = z.object({ rating: z.number().int().min(1).max(5), comment: z.string().trim().max(2000).optional() }).safeParse(await c.req.json().catch(() => null));
  if (!parsed.success) throw new ApiError(400, 'VALIDATION_ERROR', 'Avis invalide.');
  const data = await c.get('db').begin(async (tx) => {
    const owned = await tx`select id from bookings where user_id=${c.get('user').id} and experience_id=${c.req.param('id')} and status='paid' limit 1`;
    if (!owned.length) throw new ApiError(403, 'BOOKING_REQUIRED', 'Un ticket payé est nécessaire pour laisser un avis.');
    const rows = await tx`insert into reviews(experience_id,user_id,rating,comment) values(${c.req.param('id')},${c.get('user').id},${parsed.data.rating},${parsed.data.comment ?? null}) on conflict(user_id,experience_id) do update set rating=excluded.rating,comment=excluded.comment returning *`;
    return rows[0];
  });
  return c.json({ data }, 201);
});
communityRoutes.delete('/reviews/:id', requireUser, async (c) => {
  const rows = await c.get('db')`delete from reviews where id=${c.req.param('id')} and user_id=${c.get('user').id} returning id`;
  if (!rows.length) throw new ApiError(404, 'REVIEW_NOT_FOUND', 'Avis introuvable.');
  return c.json({ success: true });
});

communityRoutes.get('/favorites', requireUser, async (c) => {
  const data = await c.get('db')`select f.*,to_jsonb(e.*) as experience from favorites f join experiences e on e.id=f.experience_id where f.user_id=${c.get('user').id} order by f.created_at desc`;
  return c.json({ data });
});
communityRoutes.post('/favorites/:experienceId', requireUser, async (c) => {
  const rows = await c.get('db')`insert into favorites(user_id,experience_id) values(${c.get('user').id},${c.req.param('experienceId')}) on conflict(user_id,experience_id) do nothing returning *`;
  return c.json({ success: true, data: rows[0] ?? null }, rows.length ? 201 : 200);
});
communityRoutes.delete('/favorites/:experienceId', requireUser, async (c) => {
  await c.get('db')`delete from favorites where user_id=${c.get('user').id} and experience_id=${c.req.param('experienceId')}`;
  return c.json({ success: true });
});

communityRoutes.get('/notifications', requireUser, async (c) => {
  const data = await c.get('db')`select * from notifications where user_id=${c.get('user').id} order by created_at desc limit 100`;
  return c.json({ data, unread_count: data.filter((row) => !row.read && !row.read_at).length });
});
communityRoutes.get('/notifications/stream', requireUser, async (c) => streamSSE(c, async (stream) => {
  notificationListener ??= db.listen('yonwa_notification_events', (payload) => notificationEvents.dispatchEvent(new MessageEvent('notification', { data: payload })));
  await notificationListener;
  const uid = c.get('user').id;
  const abort = new AbortController();
  stream.onAbort(() => abort.abort());
  const onNotification = async (event: Event) => {
    try {
      const payload = JSON.parse((event as MessageEvent).data as string) as { user_id?: string; notification_id?: string };
      if (payload.user_id !== uid || !payload.notification_id) return;
      const rows = await c.get('db')`select * from notifications where id=${payload.notification_id} and user_id=${uid}`;
      if (rows[0]) await stream.writeSSE({ event: 'notification', id: String(rows[0].id), data: JSON.stringify(rows[0]) });
    } catch { /* client disconnect and malformed database notification are isolated */ }
  };
  notificationEvents.addEventListener('notification', onNotification);
  try {
    await stream.writeSSE({ event: 'ready', data: JSON.stringify({ user_id: uid }) });
    while (!abort.signal.aborted) {
      await stream.sleep(20_000);
      if (!abort.signal.aborted) await stream.writeSSE({ event: 'ping', data: Date.now().toString() });
    }
  } finally { notificationEvents.removeEventListener('notification', onNotification); }
}));
communityRoutes.patch('/notifications/:id/read', requireUser, async (c) => {
  const rows = await c.get('db')`update notifications set read=true,read_at=coalesce(read_at,now()) where id=${c.req.param('id')} and user_id=${c.get('user').id} returning *`;
  if (!rows.length) throw new ApiError(404, 'NOTIFICATION_NOT_FOUND', 'Notification introuvable.');
  return c.json({ data: rows[0] });
});
communityRoutes.post('/notifications/read-all', requireUser, async (c) => {
  await c.get('db')`update notifications set read=true,read_at=coalesce(read_at,now()) where user_id=${c.get('user').id} and read=false`;
  return c.json({ success: true });
});

communityRoutes.get('/carousel', async (c) => {
  const data = await c.get('db')`select * from carousel_slides where is_active=true order by sort_order asc limit 30`;
  return c.json({ data });
});

communityRoutes.get('/events/:id/comments', async (c) => {
  const data = await c.get('db')`select ec.*,jsonb_build_object('id',p.id,'display_name',p.display_name,'avatar_url',p.avatar_url) as profiles from event_comments ec join profiles p on p.id=ec.user_id where ec.event_id=${c.req.param('id')} order by ec.created_at desc limit 100`;
  return c.json({ data });
});
communityRoutes.post('/events/:id/comments', requireUser, async (c) => {
  const parsed = z.object({ content: z.string().trim().min(1).max(2000) }).safeParse(await c.req.json().catch(() => null));
  if (!parsed.success) throw new ApiError(400, 'VALIDATION_ERROR', 'Commentaire invalide.');
  const rows = await c.get('db')`insert into event_comments(event_id,user_id,content) values(${c.req.param('id')},${c.get('user').id},${parsed.data.content}) returning *`;
  return c.json({ data: rows[0] }, 201);
});
communityRoutes.delete('/events/comments/:id', requireUser, async (c) => {
  const rows = await c.get('db')`delete from event_comments where id=${c.req.param('id')} and user_id=${c.get('user').id} returning id`;
  if (!rows.length) throw new ApiError(404, 'COMMENT_NOT_FOUND', 'Commentaire introuvable.');
  return c.json({ success: true });
});

for (const [collection, table] of [['likes', 'event_likes'], ['event-favorites', 'event_favorites']] as const) {
  communityRoutes.get(`/events/:id/${collection}`, requireUser, async (c) => {
    const rows = await c.get('db').unsafe(`select exists(select 1 from ${table} where event_id=$1 and user_id=$2) as active`, [c.req.param('id'), c.get('user').id]);
    return c.json({ active: Boolean(rows[0]?.active) });
  });
  communityRoutes.post(`/events/:id/${collection}/toggle`, requireUser, async (c) => {
    const result = await c.get('db').begin(async (tx) => {
      const existing = await tx.unsafe(`delete from ${table} where event_id=$1 and user_id=$2 returning event_id`, [c.req.param('id'), c.get('user').id]);
      if (existing.length) return false;
      await tx.unsafe(`insert into ${table}(event_id,user_id) values($1,$2) on conflict do nothing`, [c.req.param('id'), c.get('user').id]);
      return true;
    });
    return c.json({ active: result });
  });
}
