import { Hono } from 'hono';
import { z } from 'zod';
import { requireUser, type Variables } from '../../middleware';
import { ApiError } from '../../lib/errors';

export const availabilityRoutes = new Hono<{ Variables: Variables }>();
availabilityRoutes.get('/:artisanId/slots', async (c) => {
  const parsed = z.object({ date: z.string().date().optional(), from: z.string().date().optional(), days: z.coerce.number().int().min(1).max(90).default(90), experience_id: z.string().uuid().optional() }).safeParse(c.req.query());
  if (!parsed.success) throw new ApiError(400, 'VALIDATION_ERROR', 'Période de disponibilités invalide.');
  const { date, days, experience_id: experienceId } = parsed.data;
  const start = date ?? parsed.data.from ?? new Date().toISOString().slice(0, 10);
  const end = new Date(`${start}T00:00:00.000Z`); end.setUTCDate(end.getUTCDate() + (date ? 1 : days));
  const until = end.toISOString().slice(0, 10);
  const data = await c.get('db')`
    with dates as (select generate_series(${start}::date,(${until}::date - interval '1 day'),interval '1 day')::date as occurrence), slots as (
      select t.*,d.occurrence from time_slots t cross join dates d where t.artisan_id=${c.req.param('artisanId')} and t.is_active=true and (${experienceId ?? null}::uuid is null or t.experience_id is null or t.experience_id=${experienceId ?? null}::uuid)
      and ((t.recurrence='once' and t.slot_date=d.occurrence) or (t.recurrence='daily' and (t.valid_from is null or t.valid_from<=d.occurrence) and (t.valid_until is null or t.valid_until>=d.occurrence)) or (t.recurrence='weekly' and t.day_of_week=extract(dow from d.occurrence)::int and (t.valid_from is null or t.valid_from<=d.occurrence) and (t.valid_until is null or t.valid_until>=d.occurrence)))
    ) select s.id,s.artisan_id,s.experience_id,s.title,s.start_time,s.end_time,s.occurrence as slot_date,s.recurrence,s.valid_from,s.valid_until,s.day_of_week,s.is_active,s.created_at from slots s where s.occurrence + s.start_time > now()::timestamp and not exists(select 1 from bookings b where b.time_slot_id=s.id and b.date::date=s.occurrence and lower(b.status) not in ('annulée','annulee','cancelled','canceled','rejected')) order by s.occurrence,s.start_time`;
  return c.json({ data });
});
availabilityRoutes.get('/:artisanId/manage', requireUser, async (c) => {
  if (c.get('user').id !== c.req.param('artisanId')) throw new ApiError(403, 'FORBIDDEN', 'Tu ne peux consulter que tes créneaux.');
  const data = await c.get('db')`select * from time_slots where artisan_id=${c.get('user').id} order by slot_date nulls last,valid_from nulls first,start_time limit 500`;
  return c.json({ data });
});
const slotSchema = z.object({ experience_id: z.string().uuid().nullable().optional(), title: z.string().max(120).nullable().optional(), start_time: z.string().regex(/^\d{2}:\d{2}(:\d{2})?$/), end_time: z.string().regex(/^\d{2}:\d{2}(:\d{2})?$/), slot_date: z.string().date().nullable().optional(), recurrence: z.enum(['once','daily','weekly']), valid_from: z.string().date().nullable().optional(), valid_until: z.string().date().nullable().optional(), day_of_week: z.number().int().min(0).max(6).nullable().optional(), is_active: z.boolean().default(true) });
availabilityRoutes.post('/:artisanId/manage', requireUser, async (c) => {
  if (c.get('user').id !== c.req.param('artisanId')) throw new ApiError(403, 'FORBIDDEN', 'Tu ne peux gérer que tes créneaux.');
  const parsed = slotSchema.safeParse(await c.req.json().catch(() => null));
  if (!parsed.success) throw new ApiError(400, 'VALIDATION_ERROR', 'Créneau invalide.');
  const v = parsed.data;
  const rows = await c.get('db')`insert into time_slots(artisan_id,experience_id,title,start_time,end_time,slot_date,recurrence,valid_from,valid_until,day_of_week,is_active) values(${c.get('user').id},${v.experience_id ?? null},${v.title ?? null},${v.start_time},${v.end_time},${v.slot_date ?? null},${v.recurrence},${v.valid_from ?? null},${v.valid_until ?? null},${v.day_of_week ?? null},${v.is_active}) returning *`;
  return c.json({ data: rows[0] }, 201);
});
availabilityRoutes.patch('/:artisanId/manage/:slotId', requireUser, async (c) => {
  if (c.get('user').id !== c.req.param('artisanId')) throw new ApiError(403, 'FORBIDDEN', 'Tu ne peux gérer que tes créneaux.');
  const parsed = slotSchema.partial().safeParse(await c.req.json().catch(() => null));
  if (!parsed.success || !Object.keys(parsed.data ?? {}).length) throw new ApiError(400, 'VALIDATION_ERROR', 'Modifications de créneau invalides.');
  const v = parsed.data;
  const rows = await c.get('db')`update time_slots set experience_id=case when ${'experience_id' in v} then ${v.experience_id ?? null} else experience_id end,title=case when ${'title' in v} then ${v.title ?? null} else title end,start_time=coalesce(${v.start_time ?? null},start_time),end_time=coalesce(${v.end_time ?? null},end_time),slot_date=case when ${'slot_date' in v} then ${v.slot_date ?? null} else slot_date end,recurrence=coalesce(${v.recurrence ?? null},recurrence),valid_from=case when ${'valid_from' in v} then ${v.valid_from ?? null} else valid_from end,valid_until=case when ${'valid_until' in v} then ${v.valid_until ?? null} else valid_until end,day_of_week=case when ${'day_of_week' in v} then ${v.day_of_week ?? null} else day_of_week end,is_active=coalesce(${v.is_active ?? null},is_active) where id=${c.req.param('slotId')} and artisan_id=${c.get('user').id} returning *`;
  if (!rows.length) throw new ApiError(404, 'SLOT_NOT_FOUND', 'Créneau introuvable.');
  return c.json({ data: rows[0] });
});
availabilityRoutes.delete('/:artisanId/manage/:slotId', requireUser, async (c) => {
  if (c.get('user').id !== c.req.param('artisanId')) throw new ApiError(403, 'FORBIDDEN', 'Tu ne peux gérer que tes créneaux.');
  const rows = await c.get('db')`delete from time_slots where id=${c.req.param('slotId')} and artisan_id=${c.get('user').id} returning id`;
  if (!rows.length) throw new ApiError(404, 'SLOT_NOT_FOUND', 'Créneau introuvable.');
  return c.json({ success: true });
});
