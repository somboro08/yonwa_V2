import { Hono } from 'hono';
import { z } from 'zod';
import { requireUser, type Variables } from '../../middleware';
import { ApiError } from '../../lib/errors';
import { inspectObject, objectKey, signedUpload } from '../../lib/storage';

const policy: Record<string, { maxBytes: number; mime: string[]; private: boolean; logicalPrefix: string }> = {
  avatars: { maxBytes: 5 * 1024 * 1024, mime: ['image/jpeg', 'image/png', 'image/webp'], private: false, logicalPrefix: 'avatars' },
  'experience-images': { maxBytes: 12 * 1024 * 1024, mime: ['image/jpeg', 'image/png', 'image/webp', 'image/heic', 'image/heif'], private: false, logicalPrefix: 'experiences' },
  'immersive-media': { maxBytes: 50 * 1024 * 1024, mime: ['image/jpeg', 'image/png', 'image/webp', 'image/avif', 'video/mp4', 'video/webm', 'video/quicktime'], private: false, logicalPrefix: 'immersive' },
  'chat-attachments': { maxBytes: 20 * 1024 * 1024, mime: ['image/jpeg', 'image/png', 'image/webp', 'application/pdf'], private: true, logicalPrefix: 'chat' },
  'artisan-applications': { maxBytes: 20 * 1024 * 1024, mime: ['image/jpeg', 'image/png', 'image/webp', 'image/heic', 'image/heif', 'application/pdf', 'video/mp4', 'video/quicktime'], private: true, logicalPrefix: 'artisan-applications' },
  'event-media': { maxBytes: 50 * 1024 * 1024, mime: ['image/jpeg', 'image/png', 'image/webp', 'video/mp4', 'video/webm', 'video/quicktime'], private: false, logicalPrefix: 'events' },
  'video_immersive': { maxBytes: 100 * 1024 * 1024, mime: ['video/mp4', 'video/webm', 'video/quicktime'], private: false, logicalPrefix: 'legacy-video-immersive' },
  'carousel-media': { maxBytes: 20 * 1024 * 1024, mime: ['image/jpeg', 'image/png', 'image/webp', 'video/mp4'], private: false, logicalPrefix: 'carousel' },
};
export const storageRoutes = new Hono<{ Variables: Variables }>();
const schema = z.object({ bucket: z.string().min(1).max(60), filename: z.string().min(1).max(180), content_type: z.string().min(3).max(120), size: z.number().int().positive().max(100 * 1024 * 1024), scope_id: z.string().uuid().optional() });
storageRoutes.post('/signed-upload', requireUser, async (c) => {
  const parsed = schema.safeParse(await c.req.json().catch(() => null));
  if (!parsed.success) throw new ApiError(400, 'VALIDATION_ERROR', 'Fichier invalide.');
  const { bucket, filename, content_type, size, scope_id: scopeId } = parsed.data;
  const rule = policy[bucket];
  if (!rule || !rule.mime.includes(content_type) || size > rule.maxBytes) throw new ApiError(415, 'FILE_NOT_ALLOWED', 'Type ou taille de fichier non autorisé.');
  if (['experience-images','immersive-media'].includes(bucket)) {
    const profiles = await c.get('db')`select is_artisan from profiles where id=${c.get('user').id}`;
    if (profiles[0]?.is_artisan !== true) throw new ApiError(403, 'ARTISAN_REQUIRED', 'Ce dépôt est réservé aux artisans validés.');
  }
  if (['event-media','carousel-media','video_immersive'].includes(bucket)) {
    const profiles = await c.get('db')`select is_admin from profiles where id=${c.get('user').id}`;
    if (profiles[0]?.is_admin !== true) throw new ApiError(403, 'ADMIN_REQUIRED', 'Ce dépôt est réservé à l’administration.');
  }
  const ext = filename.toLowerCase().split('.').pop()?.replace(/[^a-z0-9]/g, '').slice(0, 8) || 'bin';
  if (bucket === 'chat-attachments') {
    if (!scopeId) throw new ApiError(400, 'SCOPE_REQUIRED', 'La conversation doit être précisée pour ce fichier.');
    const rows = await c.get('db')`select id from conversations where id=${scopeId} and (participant_one=${c.get('user').id} or participant_two=${c.get('user').id})`;
    if (!rows.length) throw new ApiError(403, 'UPLOAD_FORBIDDEN', 'Tu ne peux pas joindre de fichier à cette conversation.');
  } else if (scopeId) throw new ApiError(400, 'SCOPE_NOT_ALLOWED', 'Ce dépôt n’accepte pas de contexte externe.');
  const key = bucket === 'chat-attachments'
    ? `${rule.logicalPrefix}/${scopeId}/${c.get('user').id}/${crypto.randomUUID()}.${ext}`
    : objectKey(rule.logicalPrefix, c.get('user').id, `${crypto.randomUUID()}.${ext}`);
  const signed = await signedUpload(bucket, key, content_type, size, rule.private);
  await c.get('db')`insert into file_objects(object_key,owner_id,logical_bucket,content_type,expected_size,is_private,status) values(${key},${c.get('user').id},${bucket},${content_type},${size},${rule.private},'pending')`;
  return c.json({ bucket, path: key, upload_method: 'PUT', upload_url: signed.uploadUrl, public_url: rule.private ? null : signed.publicUrl, headers: { 'Content-Type': content_type }, expires_in: 300, max_bytes: rule.maxBytes, private: rule.private }, 201);
});
storageRoutes.post('/complete-upload', requireUser, async (c) => {
  const parsed = z.object({ path: z.string().min(1).max(1000) }).safeParse(await c.req.json().catch(() => null));
  if (!parsed.success) throw new ApiError(400, 'VALIDATION_ERROR', 'Chemin de fichier invalide.');
  const rows = await c.get('db')`select * from file_objects where object_key=${parsed.data.path} and owner_id=${c.get('user').id} and status='pending'`;
  const file = rows[0];
  if (!file) throw new ApiError(404, 'UPLOAD_NOT_FOUND', 'Dépôt introuvable ou déjà validé.');
  const rule = policy[file.logical_bucket];
  if (!rule) throw new ApiError(400, 'UPLOAD_BUCKET_INVALID', 'Espace de stockage invalide.');
  let metadata: { size: number; contentType: string };
  try { metadata = await inspectObject(file.object_key, rule.private); }
  catch { throw new ApiError(409, 'UPLOAD_NOT_COMPLETE', 'Le fichier n’a pas encore été reçu par le stockage.'); }
  if (metadata.size !== Number(file.expected_size) || metadata.size > rule.maxBytes || metadata.contentType !== file.content_type || !rule.mime.includes(metadata.contentType)) throw new ApiError(415, 'UPLOAD_CONTENT_MISMATCH', 'Le contenu réel ne correspond pas au type ou à la taille déclarée.');
  await c.get('db')`update file_objects set status='ready',verified_at=now() where object_key=${file.object_key} and owner_id=${c.get('user').id}`;
  return c.json({ path: file.object_key, content_type: metadata.contentType, size: metadata.size, ready: true });
});

storageRoutes.post('/signed-download', requireUser, async (c) => {
  const parsed = z.object({ bucket: z.string().min(1).max(60), path: z.string().min(1).max(1000) }).safeParse(await c.req.json().catch(() => null));
  if (!parsed.success) throw new ApiError(400, 'VALIDATION_ERROR', 'Fichier demandé invalide.');
  const rule = policy[parsed.data.bucket];
  if (!rule || !rule.private) throw new ApiError(403, 'FILE_FORBIDDEN', 'Tu ne peux pas consulter ce fichier.');
  if (parsed.data.bucket === 'chat-attachments') {
    // Chat object keys are scoped by conversation and uploader, not just by the
    // requesting user's id. Require both conversation membership and a verified
    // completed upload before issuing a temporary URL.
    const rows = await c.get('db')`
      select f.object_key
      from file_objects f
      join conversations cv on cv.id::text = split_part(f.object_key, '/', 2)
      where f.object_key=${parsed.data.path}
        and f.logical_bucket='chat-attachments'
        and f.status='ready'
        and (cv.participant_one=${c.get('user').id} or cv.participant_two=${c.get('user').id})
    `;
    if (!rows.length) throw new ApiError(403, 'FILE_FORBIDDEN', 'Tu ne peux pas consulter ce fichier.');
  } else {
    const rows = await c.get('db')`select object_key from file_objects where object_key=${parsed.data.path} and logical_bucket=${parsed.data.bucket} and owner_id=${c.get('user').id} and status='ready'`;
    if (!rows.length || !parsed.data.path.startsWith(`${rule.logicalPrefix}/${c.get('user').id}/`)) throw new ApiError(403, 'FILE_FORBIDDEN', 'Tu ne peux pas consulter ce fichier.');
  }
  const { signedDownload } = await import('../../lib/storage');
  return c.json({ url: await signedDownload(parsed.data.path, 900), expires_in: 900 });
});
