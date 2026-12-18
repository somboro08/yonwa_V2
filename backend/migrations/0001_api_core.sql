-- Tables techniques du backend Go. Elles vivent dans le schéma public de la
-- base Supabase : RLS activée SANS politique + droits retirés à anon/authenticated,
-- donc inaccessibles depuis PostgREST ; seul le rôle de connexion du backend les lit.

create table if not exists public.api_revoked_sessions (
  session_id text primary key,
  user_id uuid,
  revoked_at timestamptz not null default now(),
  expires_at timestamptz not null
);
create index if not exists api_revoked_sessions_exp_idx on public.api_revoked_sessions (expires_at);

create table if not exists public.api_rate_limits (
  key text primary key,
  window_start timestamptz not null,
  count integer not null default 0
);

create table if not exists public.api_idempotency_keys (
  user_id uuid not null,
  key text not null,
  method text not null,
  path text not null,
  request_hash text not null,
  status integer,
  response jsonb,
  created_at timestamptz not null default now(),
  completed_at timestamptz,
  primary key (user_id, key)
);
create index if not exists api_idempotency_created_idx on public.api_idempotency_keys (created_at);

create table if not exists public.api_audit_log (
  id bigserial primary key,
  actor_id uuid,
  action text not null,
  entity text,
  entity_id text,
  ip text,
  request_id text,
  meta jsonb not null default '{}'::jsonb,
  created_at timestamptz not null default now()
);
create index if not exists api_audit_actor_idx on public.api_audit_log (actor_id, created_at desc);
create index if not exists api_audit_entity_idx on public.api_audit_log (entity, entity_id);

create table if not exists public.api_payment_attempts (
  id uuid primary key default gen_random_uuid(),
  booking_id uuid not null references public.bookings(id) on delete cascade,
  payment_link_id uuid references public.booking_payment_links(id) on delete set null,
  user_id uuid,
  provider text not null,
  provider_ref text,
  amount_fcfa integer not null check (amount_fcfa >= 0),
  currency text not null default 'XOF',
  status text not null default 'initiated'
    check (status in ('initiated', 'pending', 'succeeded', 'failed', 'cancelled')),
  payload_enc text,                 -- charge utile fournisseur chiffrée (AES-GCM)
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);
create unique index if not exists api_payment_attempts_provider_ref_uidx
  on public.api_payment_attempts (provider, provider_ref) where provider_ref is not null;
create index if not exists api_payment_attempts_booking_idx on public.api_payment_attempts (booking_id);

create table if not exists public.api_webhook_events (
  provider text not null,
  event_id text not null,
  received_at timestamptz not null default now(),
  processed_at timestamptz,
  outcome text,
  primary key (provider, event_id)
);

create table if not exists public.api_upload_intents (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null,
  bucket text not null,
  object_path text not null,
  mime_type text not null,
  max_bytes bigint not null,
  purpose text not null default 'generic',
  status text not null default 'pending' check (status in ('pending', 'completed', 'expired', 'rejected')),
  size_bytes bigint,
  created_at timestamptz not null default now(),
  expires_at timestamptz not null,
  completed_at timestamptz,
  unique (bucket, object_path)
);
create index if not exists api_upload_intents_user_idx on public.api_upload_intents (user_id, created_at desc);

create table if not exists public.api_ai_usage (
  user_id uuid not null,
  day date not null default (now() at time zone 'UTC')::date,
  requests integer not null default 0,
  primary key (user_id, day)
);

-- Carrousel de la page d'accueil (consommé par le mobile, absent des migrations historiques).
create table if not exists public.carousel_slides (
  id uuid primary key default gen_random_uuid(),
  image_url text not null default '',
  title text not null default '',
  subtitle text not null default '',
  tag text not null default '',
  sort_order integer not null default 0,
  is_active boolean not null default true,
  created_at timestamptz not null default now()
);

do $$
declare t text;
begin
  foreach t in array array[
    'api_revoked_sessions', 'api_rate_limits', 'api_idempotency_keys', 'api_audit_log',
    'api_payment_attempts', 'api_webhook_events', 'api_upload_intents', 'api_ai_usage'
  ] loop
    execute format('alter table public.%I enable row level security', t);
    execute format('revoke all on public.%I from anon, authenticated', t);
  end loop;
end $$;

alter table public.carousel_slides enable row level security;
drop policy if exists "carousel_public_read" on public.carousel_slides;
create policy "carousel_public_read" on public.carousel_slides for select using (is_active);
revoke insert, update, delete on public.carousel_slides from anon, authenticated;
