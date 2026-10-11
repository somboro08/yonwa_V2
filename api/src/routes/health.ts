import { Hono } from 'hono';
import { checkDatabase } from '../lib/database';

export const healthRoutes = new Hono();
healthRoutes.get('/live', (c) => c.json({ status: 'ok' }));
healthRoutes.get('/ready', async (c) => {
  try { await checkDatabase(); return c.json({ status: 'ready', dependencies: { postgresql: 'ok' } }); }
  catch { return c.json({ status: 'not_ready', dependencies: { postgresql: 'unavailable' } }, 503); }
});
