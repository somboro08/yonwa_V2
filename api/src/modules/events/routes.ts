import { Hono } from 'hono';
import { type Variables } from '../../middleware';

export const eventRoutes = new Hono<{ Variables: Variables }>();
eventRoutes.get('/', async (c) => {
  const data = await c.get('db')`select e.*,coalesce(jsonb_agg(m order by m.order_index) filter(where m.id is not null),'[]'::jsonb) as event_media from events e left join event_media m on m.event_id=e.id where e.is_active=true group by e.id order by e.event_date asc limit 50`;
  return c.json({ data });
});
