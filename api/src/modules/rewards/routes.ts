import { Hono } from 'hono';
import { z } from 'zod';
import { requireUser, type Variables } from '../../middleware';
import { ApiError } from '../../lib/errors';

export const rewardRoutes = new Hono<{ Variables: Variables }>();
rewardRoutes.get('/scratch-cards', requireUser, async (c) => {
  const data = await c.get('db')`select * from scratch_cards where user_id=${c.get('user').id} order by created_at desc limit 100`;
  return c.json({ data });
});
rewardRoutes.post('/scratch-cards/:id/reveal', requireUser, async (c) => {
  const parsed = z.object({}).safeParse(await c.req.json().catch(() => ({})));
  if (!parsed.success) throw new ApiError(400, 'VALIDATION_ERROR', 'Requête invalide.');
  const reward = await c.get('db').begin(async (tx) => {
    const rows = await tx`select * from scratch_cards where id=${c.req.param('id')} and user_id=${c.get('user').id} for update`;
    const card = rows[0];
    if (!card) throw new ApiError(404, 'SCRATCH_CARD_NOT_FOUND', 'Carte introuvable.');
    if (card.status !== 'UNSCRATCHED' || (card.expires_at && new Date(card.expires_at) <= new Date())) throw new ApiError(409, 'SCRATCH_CARD_USED', 'Cette carte a déjà été révélée ou a expiré.');
    const random = crypto.getRandomValues(new Uint32Array(1))[0]! / 0x1_0000_0000;
    const type = random > 0.8 ? 'PERCENT_DISCOUNT' : random > 0.5 ? 'FIXED_DISCOUNT' : 'NONE';
    const value = type === 'PERCENT_DISCOUNT' ? 10 : type === 'FIXED_DISCOUNT' ? 1000 : 0;
    const updated = await tx`update scratch_cards set status='REVEALED',reward_type=${type},reward_value=${value},revealed_at=now() where id=${card.id} and status='UNSCRATCHED' returning *`;
    if (!updated.length) throw new ApiError(409, 'SCRATCH_CARD_USED', 'Cette carte vient d’être révélée.');
    return updated[0];
  });
  return c.json({ success: true, reward });
});
