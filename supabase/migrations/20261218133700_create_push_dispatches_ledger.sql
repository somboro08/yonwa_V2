create table if not exists public.push_dispatches (
  event_type text not null,
  entity_id uuid not null,
  created_at timestamptz not null default now(),
  primary key (event_type, entity_id)
);

alter table public.push_dispatches enable row level security;
revoke all on table public.push_dispatches from anon, authenticated;

comment on table public.push_dispatches is
  'Idempotency ledger for push dispatch. Accessible only to trusted server-side service-role code.';
