import { Hono } from 'hono';
import { z } from 'zod';
import { requireUser, type Variables } from '../../middleware';
import { ApiError } from '../../lib/errors';
import { streamSSE } from 'hono/streaming';
import { db } from '../../lib/database';
import { signedDownload } from '../../lib/storage';

export const messagingRoutes = new Hono<{ Variables: Variables }>();
const messageEvents = new EventTarget();
let listenerReady: Promise<unknown> | null = null;
function startMessageListener() {
  listenerReady ??= db.listen('yonwa_message_events', (payload) => messageEvents.dispatchEvent(new MessageEvent('message', { data: payload })));
  return listenerReady;
}
messagingRoutes.get('/conversations', requireUser, async (c) => {
  const uid = c.get('user').id;
  const data = await c.get('db')`select c.*,jsonb_build_object('id',p1.id,'display_name',p1.display_name,'avatar_url',p1.avatar_url) as participant_one_profile,jsonb_build_object('id',p2.id,'display_name',p2.display_name,'avatar_url',p2.avatar_url) as participant_two_profile from conversations c join profiles p1 on p1.id=c.participant_one join profiles p2 on p2.id=c.participant_two where c.participant_one=${uid} or c.participant_two=${uid} order by c.last_message_at desc nulls last limit 100`;
  return c.json({ data });
});
messagingRoutes.post('/conversations', requireUser, async (c) => {
  const parsed = z.object({ booking_id: z.string().uuid(), participant_two: z.string().uuid() }).safeParse(await c.req.json().catch(() => null));
  if (!parsed.success) throw new ApiError(400, 'VALIDATION_ERROR', 'Réservation de messagerie invalide.');
  const data = await c.get('db').begin(async (tx) => {
    const rows = await tx`select b.id,b.user_id,b.experience_id,b.experience_title,e.guide_id,p.display_name,p.avatar_url from bookings b join experiences e on e.id=b.experience_id join profiles p on p.id=e.guide_id where b.id=${parsed.data.booking_id} and b.user_id=${c.get('user').id} for share`;
    const booking = rows[0];
    if (!booking || booking.guide_id !== parsed.data.participant_two) throw new ApiError(403, 'CONVERSATION_FORBIDDEN', 'Cette réservation ne permet pas d’ouvrir cette conversation.');
    const existing = await tx`select * from conversations where booking_id=${booking.id} limit 1`;
    if (existing.length) return existing[0];
    const inserted = await tx`insert into conversations(booking_id,experience_id,experience_title,participant_one,participant_two,participant_two_name,participant_two_avatar) values(${booking.id},${booking.experience_id},${booking.experience_title},${booking.user_id},${booking.guide_id},${booking.display_name},${booking.avatar_url}) returning *`;
    return inserted[0];
  });
  return c.json({ data }, 201);
});
messagingRoutes.get('/conversations/:id/messages', requireUser, async (c) => {
  const limit = Math.min(100, Math.max(1, Number(c.req.query('limit') || 50)));
  const data = await c.get('db')`select m.* from messages m join conversations c on c.id=m.conversation_id where m.conversation_id=${c.req.param('id')} and (c.participant_one=${c.get('user').id} or c.participant_two=${c.get('user').id}) order by m.created_at desc limit ${limit}`;
  const ordered = data.reverse();
  const withUrls = await Promise.all(ordered.map(async (message) => message.attachment_path ? { ...message, attachment_url: await signedDownload(message.attachment_path, 3600) } : message));
  return c.json({ data: withUrls });
});
messagingRoutes.post('/conversations/:id/read', requireUser, async (c) => {
  const rows = await c.get('db')`update messages set read=true where conversation_id=${c.req.param('id')} and receiver_id=${c.get('user').id} and read=false returning id`;
  return c.json({ success: true, updated: rows.length });
});
messagingRoutes.get('/conversations/:id/stream', requireUser, async (c) => {
  const id = c.req.param('id');
  const allowed = await c.get('db')`select id from conversations where id=${id} and (participant_one=${c.get('user').id} or participant_two=${c.get('user').id})`;
  if (!allowed.length) throw new ApiError(404, 'CONVERSATION_NOT_FOUND', 'Conversation introuvable.');
  return streamSSE(c, async (stream) => {
    await startMessageListener();
    const abort = new AbortController();
    const onClose = () => abort.abort();
    stream.onAbort(onClose);
    const onMessage = async (event: Event) => {
      try {
        const payload = JSON.parse((event as MessageEvent).data as string) as { conversation_id?: string; message_id?: string };
        if (payload.conversation_id !== id || !payload.message_id) return;
        const rows = await c.get('db')`select * from messages where id=${payload.message_id} and conversation_id=${id}`;
        if (rows[0]) await stream.writeSSE({ event: 'message', id: String(rows[0].id), data: JSON.stringify(rows[0]) });
      } catch { /* a dropped client or malformed notification is isolated */ }
    };
    messageEvents.addEventListener('message', onMessage);
    try {
      await stream.writeSSE({ event: 'ready', data: JSON.stringify({ conversation_id: id }) });
      while (!abort.signal.aborted) {
        await stream.sleep(20_000);
        if (!abort.signal.aborted) await stream.writeSSE({ event: 'ping', data: Date.now().toString() });
      }
    } finally {
      messageEvents.removeEventListener('message', onMessage);
    }
  });
});
messagingRoutes.post('/conversations/:id/messages', requireUser, async (c) => {
  const parsed = z.object({ content: z.string().max(5000).default(''), attachment_path: z.string().max(1000).optional(), attachment_name: z.string().max(255).optional(), attachment_mime_type: z.string().max(120).optional() }).refine((x) => x.content.trim().length > 0 || Boolean(x.attachment_path)).safeParse(await c.req.json().catch(() => null));
  if (!parsed.success) throw new ApiError(400, 'VALIDATION_ERROR', 'Message invalide.');
  const db = c.get('db');
  const data = await db.begin(async (tx) => {
    const found = await tx`select id,participant_one,participant_two from conversations where id=${c.req.param('id')} and (participant_one=${c.get('user').id} or participant_two=${c.get('user').id}) for update`;
    if (!found.length) throw new ApiError(403, 'MESSAGE_FORBIDDEN', 'Conversation introuvable ou accès refusé.');
    const conversation = found[0];
    const receiver = conversation.participant_one === c.get('user').id ? conversation.participant_two : conversation.participant_one;
    if (parsed.data.attachment_path && !parsed.data.attachment_path.startsWith(`chat/${c.req.param('id')}/${c.get('user').id}/`)) throw new ApiError(400, 'ATTACHMENT_PATH_INVALID', 'Le fichier ne correspond pas à cette conversation.');
    if (parsed.data.attachment_path) {
      const object = await tx`select 1 from file_objects where object_key=${parsed.data.attachment_path} and owner_id=${c.get('user').id} and logical_bucket='chat-attachments' and status='ready'`;
      if (!object.length) throw new ApiError(403, 'ATTACHMENT_NOT_OWNED', 'Le fichier joint est introuvable ou n’appartient pas à cette session.');
    }
    const inserted = await tx`insert into messages(conversation_id,sender_id,receiver_id,content,attachment_path,attachment_name,attachment_mime_type) values(${c.req.param('id')},${c.get('user').id},${receiver},${parsed.data.content},${parsed.data.attachment_path ?? null},${parsed.data.attachment_name ?? null},${parsed.data.attachment_mime_type ?? null}) returning *`;
    await tx`update conversations set last_message=${parsed.data.content.slice(0,300) || '📷 Photo'},last_message_at=now() where id=${c.req.param('id')}`;
    return inserted[0];
  });
  return c.json({ data }, 201);
});
