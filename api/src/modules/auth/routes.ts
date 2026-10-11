import { Hono } from 'hono';
import { requireUser, type Variables } from '../../middleware';

export const authRoutes = new Hono<{ Variables: Variables }>();
authRoutes.get('/me', requireUser, async (c) => {
  const user = c.get('user');
  const rows = await c.get('db')`insert into profiles(id,email,display_name) values(${user.id},${user.email},${String(user.metadata.display_name ?? user.metadata.full_name ?? user.email?.split('@')[0] ?? '')}) on conflict(id) do update set email=coalesce(excluded.email,profiles.email) returning *`;
  return c.json({ user: { id: user.id, email: user.email, metadata: user.metadata }, profile: rows[0] ?? null });
});
