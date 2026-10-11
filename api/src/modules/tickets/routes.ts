import { Hono } from 'hono';
import { z } from 'zod';
import { requireUser, type Variables } from '../../middleware';
import { ApiError } from '../../lib/errors';

export const ticketRoutes = new Hono<{ Variables: Variables }>();
ticketRoutes.get('/', requireUser, async (c) => {
  const data = await c.get('db')`select t.*,jsonb_build_object('title',e.title,'images',e.images,'guide_id',e.guide_id) as experiences from tickets t left join experiences e on e.id=t.experience_id where t.purchaser_user_id=${c.get('user').id} order by t.created_at desc limit 100`;
  return c.json({ data });
});
ticketRoutes.post('/validate', requireUser, async (c) => {
  const parsed = z.object({ qr_token: z.string().min(8).max(300).optional(), ticket_code: z.string().min(4).max(100).optional() }).refine((x) => Boolean(x.qr_token || x.ticket_code)).safeParse(await c.req.json().catch(() => null));
  if (!parsed.success) throw new ApiError(400, 'VALIDATION_ERROR', 'Identifiant de ticket manquant ou invalide.');
  await c.get('db').begin(async (tx) => {
    const rows = parsed.data.qr_token ? await tx`select t.*,e.guide_id from tickets t join experiences e on e.id=t.experience_id where t.qr_token=${parsed.data.qr_token} for update of t` : await tx`select t.*,e.guide_id from tickets t join experiences e on e.id=t.experience_id where t.ticket_code=${parsed.data.ticket_code!} for update of t`;
    const ticket = rows[0];
    if (!ticket) throw new ApiError(404, 'TICKET_NOT_FOUND', 'Ticket introuvable.');
    const profile = await tx`select is_admin from profiles where id=${c.get('user').id}`;
    if (ticket.guide_id !== c.get('user').id && profile[0]?.is_admin !== true) throw new ApiError(403, 'TICKET_FORBIDDEN', 'Tu ne peux pas valider ce ticket.');
    if (ticket.status !== 'VALID') throw new ApiError(409, 'TICKET_NOT_VALID', 'Ce ticket est déjà utilisé, annulé ou expiré.');
    await tx`update tickets set status='USED',used_at=now(),checked_in_by=${c.get('user').id} where id=${ticket.id} and status='VALID'`;
    await tx`insert into ticket_access_logs(ticket_id,action,acted_by) values(${ticket.id},'VALIDATED',${c.get('user').id})`;
  });
  return c.json({ success: true });
});
