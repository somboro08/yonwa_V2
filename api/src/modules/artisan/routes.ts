import { Hono } from 'hono';
import { z } from 'zod';
import { requireUser, type Variables } from '../../middleware';
import { ApiError } from '../../lib/errors';

export const artisanRoutes = new Hono<{ Variables: Variables }>();
artisanRoutes.get('/application', requireUser, async (c) => {
  const rows = await c.get('db')`select * from artisan_applications where user_id=${c.get('user').id} limit 1`;
  return c.json({ data: rows[0] ?? null });
});
artisanRoutes.get('/application/messages', requireUser, async (c) => {
  const rows = await c.get('db')`select id from artisan_applications where user_id=${c.get('user').id}`;
  if (!rows.length) return c.json({ data: [] });
  const data = await c.get('db')`select m.*,p.display_name as sender_name from artisan_application_messages m join profiles p on p.id=m.sender_id where m.application_id=${rows[0].id} order by m.created_at`;
  return c.json({ data });
});
artisanRoutes.get('/ledger', requireUser, async (c) => {
  const uid = c.get('user').id;
  const [totals] = await c.get('db')`select coalesce((select sum(b.total_fcfa) from bookings b join experiences e on e.id=b.experience_id where e.guide_id=${uid} and b.status='paid' and b.payment_status in ('success','completed')),0)::bigint as gross,coalesce((select sum(amount_fcfa) from booking_refunds where artisan_id=${uid} and status='completed'),0)::bigint as refunded,coalesce((select sum(amount_fcfa) from artisan_payout_requests where artisan_id=${uid} and status in ('requested','processing','paid')),0)::bigint as withdrawn`;
  const payouts = await c.get('db')`select * from artisan_payout_requests where artisan_id=${uid} order by created_at desc limit 100`;
  const refunds = await c.get('db')`select r.*,jsonb_build_object('id',b.id,'experience_id',b.experience_id,'experience_title',b.experience_title) as bookings from booking_refunds r join bookings b on b.id=r.booking_id where r.artisan_id=${uid} order by r.created_at desc limit 100`;
  const bookings = await c.get('db')`select b.*,e.guide_id from bookings b join experiences e on e.id=b.experience_id where e.guide_id=${uid} order by b.created_at desc limit 200`;
  const ids = bookings.map((b) => b.id);
  const links = ids.length ? await c.get('db')`select * from booking_payment_links where booking_id in ${c.get('db').array(ids)} order by participant_index` : [];
  return c.json({ balance: Number(totals.gross) - Number(totals.refunded) - Number(totals.withdrawn), totals, bookings, links, payouts, refunds });
});
const draftSchema = z.object({ current_step: z.number().int().min(1).max(6), activity_name: z.string().max(180).optional(), activity_type: z.string().max(120).optional(), activity_description: z.string().max(5000).optional(), activity_years: z.number().int().min(0).max(100).nullable().optional(), manager_full_name: z.string().max(180).optional(), manager_role: z.string().max(120).optional(), manager_phone: z.string().max(40).optional(), manager_email: z.string().email().max(180).or(z.literal('')).optional(), business_address: z.string().max(300).optional(), city: z.string().max(120).optional(), district: z.string().max(120).optional(), activity_location: z.string().max(300).optional(), latitude: z.number().min(-90).max(90).nullable().optional(), longitude: z.number().min(-180).max(180).nullable().optional(), unit_price_fcfa: z.number().int().positive().max(100_000_000).nullable().optional(), unit_label: z.string().max(80).optional(), duration: z.string().max(100).optional(), group_size: z.string().max(100).optional(), audience: z.string().max(500).optional(), availability: z.record(z.string(), z.unknown()).optional(), media_paths: z.array(z.string().max(500)).max(20).optional(), identity_document_path: z.string().max(500).nullable().optional() });
artisanRoutes.put('/application/draft', requireUser, async (c) => {
  const parsed = draftSchema.safeParse(await c.req.json().catch(() => null));
  if (!parsed.success) throw new ApiError(400, 'VALIDATION_ERROR', 'Données de candidature invalides.');
  const uid = c.get('user').id;
  const db = c.get('db');
  const existingRows = await db`select id,status from artisan_applications where user_id=${uid} for update`;
  const existing = existingRows[0];
  if (existing && existing.status !== 'draft') throw new ApiError(409, 'APPLICATION_LOCKED', 'Cette candidature a déjà été envoyée.');
  const values = parsed.data;
  for (const path of [...(values.media_paths ?? []), ...(values.identity_document_path ? [values.identity_document_path] : [])]) {
    if (!path.startsWith(`artisan-applications/${uid}/`) || path.includes('..')) throw new ApiError(400, 'INVALID_UPLOAD_PATH', 'Un fichier de candidature ne correspond pas à ce compte.');
  }
  if (!existing) {
    const rows = await db`insert into artisan_applications(user_id,current_step) values(${uid},${values.current_step}) returning *`;
    return c.json({ data: rows[0] }, 201);
  }
  const keys = Object.keys(values) as (keyof typeof values)[];
  const allowed = new Set(['current_step','activity_name','activity_type','activity_description','activity_years','manager_full_name','manager_role','manager_phone','manager_email','business_address','city','district','activity_location','latitude','longitude','unit_price_fcfa','unit_label','duration','group_size','audience','availability','media_paths','identity_document_path']);
  const columns = keys.filter((key) => allowed.has(key));
  const params = columns.map((key) => values[key]);
  const assignments = columns.map((key, index) => `${key}=$${index + 1}`).join(',');
  const rows = await db.unsafe(`update artisan_applications set ${assignments},updated_at=now() where user_id=$${params.length + 1} and status='draft' returning *`, [...params, uid]);
  if (!rows.length) throw new ApiError(409, 'APPLICATION_SAVE_FAILED', 'Impossible d’enregistrer le brouillon.');
  return c.json({ data: rows[0] });
});
artisanRoutes.post('/application/submit', requireUser, async (c) => {
  const uid = c.get('user').id;
  const data = await c.get('db').begin(async (tx) => {
    const rows = await tx`select * from artisan_applications where user_id=${uid} and status='draft' for update`;
    const app = rows[0];
    if (!app || app.activity_name.trim().length < 2 || app.activity_type.trim().length < 2 || app.activity_description.trim().length < 40 || app.manager_full_name.trim().length < 3 || app.manager_phone.trim().length < 6 || app.manager_email.trim().length < 5 || app.business_address.trim().length < 4 || app.city.trim().length < 2 || app.activity_location.trim().length < 4 || !app.unit_price_fcfa || !app.identity_document_path || !app.media_paths?.length || !app.identity_document_path.startsWith(`artisan-applications/${uid}/`) || app.media_paths.some((path: string) => !path.startsWith(`artisan-applications/${uid}/`))) throw new ApiError(409, 'APPLICATION_INCOMPLETE', 'La candidature est incomplète. Vérifie les informations et les justificatifs.');
    const filePaths = [...app.media_paths, app.identity_document_path];
    const files = await tx`select object_key,logical_bucket,status from file_objects where object_key=any(${filePaths}) and owner_id=${uid}`;
    if (files.length !== filePaths.length || files.some((file) => file.status !== 'ready' || file.logical_bucket !== 'artisan-applications')) throw new ApiError(409, 'APPLICATION_FILES_NOT_READY', 'Attends la fin du transfert des justificatifs avant de soumettre.');
    const updated = await tx`update artisan_applications set status='pending_review',submitted_at=now(),current_step=6,updated_at=now() where id=${app.id} returning *`;
    return updated[0];
  });
  return c.json({ data }, 202);
});
artisanRoutes.post('/application/payout', requireUser, async (c) => {
  const parsed = z.object({ amount_fcfa: z.number().int().positive().max(100_000_000), payout_method: z.enum(['mobile_money', 'bank_account']), destination_name: z.string().trim().min(2).max(150), destination_phone: z.string().max(40).optional(), destination_bank: z.string().max(100).optional(), destination_account: z.string().max(100).optional() }).safeParse(await c.req.json().catch(() => null));
  if (!parsed.success) throw new ApiError(400, 'VALIDATION_ERROR', 'Informations de retrait invalides.');
  const input = parsed.data;
  if (input.payout_method === 'mobile_money' && (input.destination_phone?.trim().length ?? 0) < 8) throw new ApiError(400, 'VALIDATION_ERROR', 'Renseigne un numéro Mobile Money valide.');
  if (input.payout_method === 'bank_account' && ((input.destination_bank?.trim().length ?? 0) < 2 || (input.destination_account?.trim().length ?? 0) < 6)) throw new ApiError(400, 'VALIDATION_ERROR', 'Renseigne une banque et un numéro de compte valides.');
  const data = await c.get('db').begin(async (tx) => {
    const profile = await tx`select is_artisan from profiles where id=${c.get('user').id} for update`;
    if (profile[0]?.is_artisan !== true) throw new ApiError(403, 'ARTISAN_REQUIRED', 'Cette fonctionnalité est réservée aux artisans validés.');
    const [earned] = await tx`select coalesce(sum(b.total_fcfa),0)::bigint as amount from bookings b join experiences e on e.id=b.experience_id where e.guide_id=${c.get('user').id} and b.status='paid' and b.payment_status in ('success','completed')`;
    const [refunds] = await tx`select coalesce(sum(amount_fcfa),0)::bigint as amount from booking_refunds where artisan_id=${c.get('user').id} and status='completed'`;
    const [payouts] = await tx`select coalesce(sum(amount_fcfa),0)::bigint as amount from artisan_payout_requests where artisan_id=${c.get('user').id} and status in ('requested','processing','paid')`;
    const available = Number(earned.amount) - Number(refunds.amount) - Number(payouts.amount);
    if (input.amount_fcfa > available) throw new ApiError(409, 'INSUFFICIENT_BALANCE', 'Le retrait dépasse le solde disponible.');
    const rows = await tx`insert into artisan_payout_requests(artisan_id,amount_fcfa,payout_method,destination_name,destination_phone,destination_bank,destination_account) values(${c.get('user').id},${input.amount_fcfa},${input.payout_method},${input.destination_name},${input.destination_phone ?? null},${input.destination_bank ?? null},${input.destination_account ?? null}) returning *`;
    return rows[0];
  });
  return c.json({ data }, 201);
});
