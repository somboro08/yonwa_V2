import { Hono } from 'hono';
import type { Context } from 'hono';
import { z } from 'zod';
import { requireUser, type Variables } from '../../middleware';
import { ApiError } from '../../lib/errors';

export const bookingRoutes = new Hono<{ Variables: Variables }>();
bookingRoutes.get('/', requireUser, async (c) => {
  const data = await c.get('db')`select b.*,coalesce(jsonb_agg(t) filter(where t.id is not null),'[]'::jsonb) as tickets from bookings b left join tickets t on t.booking_id=b.id where b.user_id=${c.get('user').id} group by b.id order by b.created_at desc limit 100`;
  return c.json({ data });
});
bookingRoutes.get('/:id', requireUser, async (c) => {
  const rows = await c.get('db')`select b.*,coalesce(jsonb_agg(distinct t) filter(where t.id is not null),'[]'::jsonb) as tickets,coalesce(jsonb_agg(distinct l) filter(where l.id is not null),'[]'::jsonb) as payment_links from bookings b left join tickets t on t.booking_id=b.id left join booking_payment_links l on l.booking_id=b.id where b.id=${c.req.param('id')} and b.user_id=${c.get('user').id} group by b.id limit 1`;
  if (!rows.length) throw new ApiError(404, 'BOOKING_NOT_FOUND', 'Réservation introuvable.');
  return c.json({ data: rows[0] });
});
bookingRoutes.post('/:id/cancel', requireUser, async (c) => {
  const changed = await c.get('db').begin(async (tx) => {
    const rows = await tx`select id,status,payment_status from bookings where id=${c.req.param('id')} and user_id=${c.get('user').id} for update`;
    const booking = rows[0];
    if (!booking) throw new ApiError(404, 'BOOKING_NOT_FOUND', 'Réservation introuvable.');
    if (['paid', 'succeeded', 'success'].includes(String(booking.payment_status).toLowerCase())) throw new ApiError(409, 'BOOKING_ALREADY_PAID', 'Une réservation déjà payée doit être annulée par le support.');
    if (['cancelled', 'canceled', 'annulée', 'annulee'].includes(String(booking.status).toLowerCase())) return booking;
    const updated = await tx`update bookings set status='cancelled',payment_status='cancelled' where id=${booking.id} returning *`;
    await tx`update booking_payment_links set status='cancelled' where booking_id=${booking.id} and status='pending'`;
    return updated[0];
  });
  return c.json({ data: changed });
});

const initSchema = z.object({ experience_id: z.string().uuid(), quantity: z.number().int().min(1).max(20), date: z.string().datetime(), full_name: z.string().trim().min(2).max(120), phone: z.string().trim().min(6).max(30), payment_method: z.enum(['cash', 'kkiapay']).default('kkiapay'), time_slot_id: z.string().uuid().nullable().optional(), coupon_code: z.string().trim().max(40).optional(), quote_only: z.boolean().optional(), note: z.string().trim().max(1000).optional() });
bookingRoutes.post('/quote', requireUser, async (c) => {
  const body = initSchema.safeParse(await c.req.json().catch(() => null));
  if (!body.success) throw new ApiError(400, 'VALIDATION_ERROR', 'Informations de réservation invalides.');
  return createBooking(c, { ...body.data, payment_method: 'cash', quote_only: true });
});
bookingRoutes.post('/', requireUser, async (c) => {
  const body = initSchema.safeParse(await c.req.json().catch(() => null));
  if (!body.success) throw new ApiError(400, 'VALIDATION_ERROR', 'Informations de réservation invalides.');
  return createBooking(c, body.data);
});

async function createBooking(c: Context<{ Variables: Variables }>, input: z.infer<typeof initSchema>) {
  const bookedAt = new Date(input.date);
  if (!Number.isFinite(bookedAt.getTime()) || bookedAt <= new Date()) throw new ApiError(400, 'DATE_INVALID', 'Choisis une date future valide.');
  const result = await c.get('db').begin(async (tx) => {
    const found = await tx`select id,title,price_fcfa,images,guide_id from experiences where id=${input.experience_id} and is_active=true for share`;
    const experience = found[0];
    if (!experience) throw new ApiError(404, 'EXPERIENCE_NOT_FOUND', 'Expérience introuvable ou inactive.');
    const baseAmount = Number(experience.price_fcfa) * input.quantity;
    if (!Number.isSafeInteger(baseAmount) || baseAmount <= 0) throw new ApiError(409, 'INVALID_PRICE', 'Prix de réservation invalide.');
    if (input.time_slot_id) {
      const slots = await tx`select * from time_slots where id=${input.time_slot_id} and is_active=true for share`;
      const slot = slots[0];
      const date = bookedAt.toISOString().slice(0, 10);
      const time = bookedAt.toISOString().slice(11, 19);
      const validRange = slot && (!slot.valid_from || String(slot.valid_from).slice(0, 10) <= date) && (!slot.valid_until || String(slot.valid_until).slice(0, 10) >= date);
      const matches = slot?.recurrence === 'once' ? String(slot.slot_date).slice(0, 10) === date : slot?.recurrence === 'daily' ? validRange : slot?.recurrence === 'weekly' ? Number(slot.day_of_week) === bookedAt.getUTCDay() && validRange : false;
      if (!slot || slot.artisan_id !== experience.guide_id || (slot.experience_id && slot.experience_id !== experience.id) || String(slot.start_time).slice(0, 8) !== time || !matches) throw new ApiError(409, 'SLOT_UNAVAILABLE', 'Ce créneau n’est pas disponible pour cette expérience.');
      const taken = await tx`select 1 from bookings where time_slot_id=${slot.id} and date::date=${date}::date and lower(status) not in ('annulée','annulee','cancelled','canceled','rejected') limit 1`;
      if (taken.length) throw new ApiError(409, 'SLOT_FULL', 'Ce créneau est déjà réservé.');
    }
    let total = baseAmount;
    let couponId: string | null = null;
    if (input.coupon_code) {
      const coupons = await tx`select * from coupons where code=${input.coupon_code.toUpperCase()} and (expires_at is null or expires_at>now()) and max_uses is not null and current_uses<max_uses for update`;
      const coupon = coupons[0];
      if (!coupon) throw new ApiError(400, 'COUPON_INVALID', 'Code promo invalide ou expiré.');
      const discount = Number(coupon.discount_value);
      if (coupon.discount_type === 'PERCENT' && discount > 0 && discount <= 100) total = Math.round(baseAmount * (1 - discount / 100));
      else if (coupon.discount_type === 'FIXED' && discount > 0) total = Math.max(0, baseAmount - discount);
      else throw new ApiError(400, 'COUPON_INVALID', 'Code promo invalide.');
      couponId = coupon.id;
    }
    if (total <= 0) throw new ApiError(400, 'AMOUNT_INVALID', 'Le total après réduction doit être supérieur à zéro.');
    if (input.quote_only) return { quote: true as const, amount: total };
    if (input.payment_method === 'cash' && total % input.quantity !== 0) throw new ApiError(400, 'CASH_AMOUNT_NOT_DIVISIBLE', 'Le total ne peut pas être réparti entre les participants.');
    const image = Array.isArray(experience.images) ? experience.images[0] ?? null : null;
    const rows = await tx`insert into bookings(experience_id,experience_title,experience_image_url,user_id,full_name,phone,participants,date,total_fcfa,status,payment_method,payment_status,note,time_slot_id) values(${experience.id},${experience.title},${image},${c.get('user').id},${input.full_name},${input.phone},${input.quantity},${bookedAt.toISOString()},${total},'pending',${input.payment_method},'pending',${input.note ?? null},${input.time_slot_id ?? null}) returning id`;
    const booking = rows[0];
    if (couponId) await tx`update coupons set current_uses=current_uses+1 where id=${couponId}`;
    if (input.payment_method === 'cash') {
      const amountEach = total / input.quantity;
      for (let index = 1; index <= input.quantity; index++) await tx`insert into booking_payment_links(booking_id,participant_index,amount_fcfa,status) values(${booking.id},${index},${amountEach},'pending') on conflict(booking_id,participant_index) do nothing`;
    }
    return { quote: false as const, booking_id: booking.id, amount: total };
  });
  return c.json(result.quote ? { amount: result.amount, payment_method: 'cash' } : { booking_id: result.booking_id, amount: result.amount }, result.quote ? 200 : 201);
}
