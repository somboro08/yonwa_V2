import { Hono } from 'hono';
import { z } from 'zod';
import { config } from '../../config';
import { ApiError } from '../../lib/errors';
import { verifyAccessToken } from '../../lib/auth';
import { requireUser, type Variables } from '../../middleware';

export const paymentRoutes = new Hono<{ Variables: Variables }>();
const uuid = z.string().uuid();

paymentRoutes.get('/participant/:token', async (c) => {
  const token = uuid.safeParse(c.req.param('token'));
  if (!token.success) throw new ApiError(404, 'PAYMENT_LINK_NOT_FOUND', 'Lien de paiement invalide ou expiré.');
  const rows = await c.get('db')`select l.id,l.booking_id,l.participant_index,l.amount_fcfa,l.status,b.experience_id,b.experience_title,b.experience_image_url,b.date,b.payment_method,b.status as booking_status from booking_payment_links l join bookings b on b.id=l.booking_id where l.token=${token.data} limit 1`;
  const link = rows[0];
  if (!link || link.status !== 'pending') throw new ApiError(404, 'PAYMENT_LINK_NOT_FOUND', 'Lien invalide ou déjà utilisé.');
  if (link.booking_status === 'paid' || !['cash','espèces','especes','cash_on_site'].includes(String(link.payment_method).toLowerCase())) throw new ApiError(409, 'BOOKING_NOT_PAYABLE', 'Cette réservation ne peut plus être payée.');
  return c.json({ payment_link_token: token.data, booking_id: link.booking_id, experience_id: link.experience_id, experience_title: link.experience_title, experience_image_url: link.experience_image_url, date: link.date, amount: link.amount_fcfa, participant_index: link.participant_index, status: 'pending' });
});

const verifySchema = z.object({ transaction_id: z.string().trim().min(4).max(200), payment_link_token: z.string().uuid().optional(), booking_id: z.string().uuid().optional() }).refine((v) => Boolean(v.payment_link_token || v.booking_id));
paymentRoutes.post('/verify', async (c) => {
  if (!config.KKIAPAY_PRIVATE_KEY) throw new ApiError(503, 'PAYMENT_NOT_CONFIGURED', 'Le paiement est temporairement indisponible.');
  const parsed = verifySchema.safeParse(await c.req.json().catch(() => null));
  if (!parsed.success) throw new ApiError(400, 'VALIDATION_ERROR', 'Référence de paiement invalide.');
  const header = c.req.header('authorization') ?? '';
  const bearer = /^Bearer\s+([\w.-]+)$/i.exec(header)?.[1];
  const user = bearer ? await verifyAccessToken(bearer) : null;
  if (parsed.data.booking_id && !user) throw new ApiError(401, 'AUTH_REQUIRED', 'Connecte-toi pour régler cette réservation.');
  const providerResponse = await fetch('https://api.kkiapay.me/api/v1/transactions/status', { method: 'POST', headers: { Accept: 'application/json', 'Content-Type': 'application/json', 'x-private-key': config.KKIAPAY_PRIVATE_KEY }, body: JSON.stringify({ transactionId: parsed.data.transaction_id }), signal: AbortSignal.timeout(10_000) }).catch(() => null);
  if (!providerResponse?.ok) throw new ApiError(502, 'PAYMENT_PROVIDER_UNAVAILABLE', 'Impossible de confirmer le paiement auprès du prestataire.');
  const payment = await providerResponse.json().catch(() => null) as { status?: string; transactionId?: string; amount?: number } | null;
  if (!payment || payment.status !== 'SUCCESS' || (payment.transactionId && payment.transactionId !== parsed.data.transaction_id) || !Number.isFinite(Number(payment.amount))) throw new ApiError(409, 'PAYMENT_UNCONFIRMED', 'Le prestataire n’a pas confirmé ce paiement.');

  const result = await c.get('db').begin(async (tx) => {
    let booking: Record<string, any>;
    let link: Record<string, any> | null = null;
    if (parsed.data.payment_link_token) {
      const links = await tx`select * from booking_payment_links where token=${parsed.data.payment_link_token} for update`;
      link = links[0];
      if (!link) throw new ApiError(404, 'PAYMENT_LINK_NOT_FOUND', 'Lien de paiement invalide.');
      if (Number(payment.amount) !== Number(link.amount_fcfa)) throw new ApiError(409, 'PAYMENT_AMOUNT_MISMATCH', 'Le montant ne correspond pas à cette place.');
      const rows = await tx`select * from bookings where id=${link.booking_id} for update`;
      booking = rows[0];
      if (!booking || booking.status === 'cancelled' || booking.status === 'canceled') throw new ApiError(409, 'BOOKING_NOT_PAYABLE', 'Cette réservation a été annulée.');
      if (link.status === 'paid' && link.kkiapay_transaction_id !== parsed.data.transaction_id) throw new ApiError(409, 'PAYMENT_ALREADY_HANDLED', 'Cette place a été payée par une autre transaction.');
      if (!['pending','paid'].includes(link.status)) throw new ApiError(409, 'PAYMENT_LINK_NOT_PAYABLE', 'Cette place ne peut pas être payée.');
    } else {
      const rows = await tx`select * from bookings where id=${parsed.data.booking_id!} and user_id=${user!.id} for update`;
      booking = rows[0];
      if (!booking) throw new ApiError(404, 'BOOKING_NOT_FOUND', 'Réservation introuvable.');
      if (Number(payment.amount) !== Number(booking.total_fcfa)) throw new ApiError(409, 'PAYMENT_AMOUNT_MISMATCH', 'Le montant ne correspond pas à la réservation.');
      if (booking.status === 'paid' && booking.kkiapay_transaction_id !== parsed.data.transaction_id) throw new ApiError(409, 'BOOKING_ALREADY_PAID', 'Cette réservation est déjà réglée.');
    }
    const transactions = await tx`select booking_id,participant_index from payment_transactions where provider='kkiapay' and provider_transaction_id=${parsed.data.transaction_id} for update`;
    const prior = transactions[0];
    const participantIndex = link ? Number(link.participant_index) : null;
    if (prior && (prior.booking_id !== booking.id || prior.participant_index !== participantIndex)) throw new ApiError(409, 'PAYMENT_TRANSACTION_REUSED', 'Cette transaction est déjà associée à un autre paiement.');
    if (!prior) await tx`insert into payment_transactions(provider,provider_transaction_id,booking_id,participant_index,amount_fcfa,status) values('kkiapay',${parsed.data.transaction_id},${booking.id},${participantIndex},${Number(payment.amount)},'confirmed')`;

    if (link && link.status !== 'paid') await tx`update booking_payment_links set status='paid',payer_user_id=${user?.id ?? booking.user_id},kkiapay_transaction_id=${parsed.data.transaction_id},paid_at=now() where id=${link.id}`;
    if (link) {
      const links = await tx`select status from booking_payment_links where booking_id=${booking.id}`;
      const allPaid = links.length >= Number(booking.participants) && links.every((item) => item.status === 'paid');
      await tx`update bookings set payment_status=${allPaid ? 'success' : 'partial'},status=${allPaid ? 'paid' : booking.status} where id=${booking.id}`;
    } else if (booking.status !== 'paid') {
      await tx`update bookings set status='paid',payment_status='success',kkiapay_transaction_id=${parsed.data.transaction_id} where id=${booking.id}`;
      if (['cash','espèces','especes','cash_on_site'].includes(String(booking.payment_method).toLowerCase())) await tx`update booking_payment_links set status='paid',payer_user_id=${booking.user_id},paid_at=now() where booking_id=${booking.id} and status='pending'`;
    }
    const indices = participantIndex === null ? Array.from({ length: Number(booking.participants) }, (_, i) => i + 1) : [participantIndex];
    for (const index of indices) {
      const ticketCode = `YON-${String(booking.id).replaceAll('-', '').slice(0, 6).toUpperCase()}-${index}`;
      await tx`insert into tickets(booking_id,experience_id,purchaser_user_id,ticket_code,qr_token,status,ticket_type) values(${booking.id},${booking.experience_id},${user?.id ?? booking.user_id},${ticketCode},${crypto.randomUUID()},'VALID','PAID') on conflict(ticket_code) do nothing`;
    }
    return { booking_id: booking.id, participant_index: participantIndex, amount: Number(payment.amount), already_paid: Boolean(prior) };
  });
  return c.json({ success: true, ...result });
});

paymentRoutes.get('/bookings', requireUser, async (c) => {
  const data = await c.get('db')`select id,status,payment_status,total_fcfa,kkiapay_transaction_id from bookings where user_id=${c.get('user').id} order by created_at desc limit 50`;
  return c.json({ data });
});
