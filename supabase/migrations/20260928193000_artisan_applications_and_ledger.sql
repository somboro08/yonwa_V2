-- Artisan applications, private identity media, review messages and seller ledgers.
create table if not exists public.artisan_applications (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null unique references public.profiles(id) on delete cascade,
  status text not null default 'draft' check (status in ('draft','pending_review','on_hold','approved','rejected')),
  current_step smallint not null default 1 check (current_step between 1 and 6),
  activity_name text not null default '',
  activity_type text not null default '',
  activity_description text not null default '',
  activity_years integer,
  manager_full_name text not null default '',
  manager_role text not null default '',
  manager_phone text not null default '',
  manager_email text not null default '',
  business_address text not null default '',
  city text not null default '',
  district text not null default '',
  activity_location text not null default '',
  latitude double precision,
  longitude double precision,
  unit_price_fcfa integer,
  unit_label text not null default 'personne',
  duration text not null default '',
  group_size text not null default '',
  audience text not null default '',
  availability jsonb not null default '{}'::jsonb,
  media_paths text[] not null default '{}',
  identity_document_path text,
  submitted_at timestamptz,
  reviewed_at timestamptz,
  reviewed_by uuid references public.profiles(id),
  admin_message text not null default '',
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

create table if not exists public.artisan_application_messages (
  id uuid primary key default gen_random_uuid(),
  application_id uuid not null references public.artisan_applications(id) on delete cascade,
  sender_id uuid not null references public.profiles(id),
  body text not null check (length(trim(body)) between 1 and 4000),
  created_at timestamptz not null default now()
);

create table if not exists public.artisan_payout_requests (
  id uuid primary key default gen_random_uuid(),
  artisan_id uuid not null references public.profiles(id),
  amount_fcfa integer not null check (amount_fcfa > 0),
  payout_method text not null check (payout_method in ('mobile_money','bank_account')),
  destination_name text not null,
  destination_phone text,
  destination_bank text,
  destination_account text,
  status text not null default 'requested' check (status in ('requested','processing','paid','rejected')),
  admin_message text not null default '',
  provider_reference text,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  paid_at timestamptz
);

create table if not exists public.booking_refunds (
  id uuid primary key default gen_random_uuid(),
  booking_id uuid not null references public.bookings(id),
  artisan_id uuid not null references public.profiles(id),
  customer_id uuid not null references public.profiles(id),
  amount_fcfa integer not null check (amount_fcfa > 0),
  reason text not null default '',
  status text not null default 'requested' check (status in ('requested','processing','completed','rejected')),
  provider_reference text,
  admin_message text not null default '',
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  completed_at timestamptz
);

create table if not exists public.booking_payment_links (
  id uuid primary key default gen_random_uuid(),
  booking_id uuid not null references public.bookings(id) on delete cascade,
  participant_index integer not null check (participant_index > 0),
  token uuid not null unique default gen_random_uuid(),
  amount_fcfa integer not null check (amount_fcfa > 0),
  status text not null default 'pending' check (status in ('pending','paid','refunded')),
  payer_user_id uuid references public.profiles(id),
  kkiapay_transaction_id text unique,
  paid_at timestamptz,
  created_at timestamptz not null default now(),
  unique (booking_id, participant_index)
);

create index if not exists artisan_applications_status_created_idx on public.artisan_applications(status, submitted_at desc);
create index if not exists artisan_application_messages_app_idx on public.artisan_application_messages(application_id, created_at);
create index if not exists artisan_payout_requests_owner_idx on public.artisan_payout_requests(artisan_id, created_at desc);
create index if not exists booking_refunds_artisan_idx on public.booking_refunds(artisan_id, created_at desc);
create index if not exists booking_payment_links_booking_idx on public.booking_payment_links(booking_id, participant_index);

alter table public.artisan_applications enable row level security;
alter table public.artisan_application_messages enable row level security;
alter table public.artisan_payout_requests enable row level security;
alter table public.booking_refunds enable row level security;
alter table public.booking_payment_links enable row level security;

drop policy if exists artisan_applications_read on public.artisan_applications;
create policy artisan_applications_read on public.artisan_applications for select to authenticated
using (user_id = auth.uid() or exists (select 1 from public.profiles p where p.id = auth.uid() and p.is_admin));
drop policy if exists artisan_applications_create on public.artisan_applications;
create policy artisan_applications_create on public.artisan_applications for insert to authenticated
with check (user_id = auth.uid() and status = 'draft');
drop policy if exists artisan_applications_save_draft on public.artisan_applications;
create policy artisan_applications_save_draft on public.artisan_applications for update to authenticated
using (user_id = auth.uid() and status = 'draft')
with check (user_id = auth.uid() and status in ('draft','pending_review'));

drop policy if exists artisan_application_messages_read on public.artisan_application_messages;
create policy artisan_application_messages_read on public.artisan_application_messages for select to authenticated
using (
  exists (select 1 from public.artisan_applications a where a.id = application_id and a.user_id = auth.uid())
  or exists (select 1 from public.profiles p where p.id = auth.uid() and p.is_admin)
);
drop policy if exists artisan_application_messages_admin_write on public.artisan_application_messages;
create policy artisan_application_messages_admin_write on public.artisan_application_messages for insert to authenticated
with check (
  sender_id = auth.uid()
  and exists (select 1 from public.profiles p where p.id = auth.uid() and p.is_admin)
);

drop policy if exists artisan_payouts_read on public.artisan_payout_requests;
create policy artisan_payouts_read on public.artisan_payout_requests for select to authenticated
using (artisan_id = auth.uid() or exists (select 1 from public.profiles p where p.id = auth.uid() and p.is_admin));
drop policy if exists artisan_payouts_request on public.artisan_payout_requests;
create policy artisan_payouts_request on public.artisan_payout_requests for insert to authenticated
with check (artisan_id = auth.uid() and status = 'requested' and exists (select 1 from public.profiles p where p.id = auth.uid() and p.is_artisan));

drop policy if exists booking_refunds_read on public.booking_refunds;
create policy booking_refunds_read on public.booking_refunds for select to authenticated
using (
  customer_id = auth.uid()
  or artisan_id = auth.uid()
  or exists (select 1 from public.profiles p where p.id = auth.uid() and p.is_admin)
);

drop policy if exists booking_payment_links_read on public.booking_payment_links;
create policy booking_payment_links_read on public.booking_payment_links for select to authenticated
using (
  exists (select 1 from public.bookings b where b.id = booking_id and b.user_id = auth.uid())
  or exists (
    select 1 from public.bookings b join public.experiences e on e.id = b.experience_id
    where b.id = booking_id and e.guide_id = auth.uid()
  )
  or exists (select 1 from public.profiles p where p.id = auth.uid() and p.is_admin)
);

insert into storage.buckets (id, name, public, file_size_limit, allowed_mime_types)
values ('artisan-applications','artisan-applications',false,104857600,array['image/jpeg','image/png','image/webp','video/mp4','video/quicktime','application/pdf'])
on conflict (id) do update set public = false, file_size_limit = excluded.file_size_limit, allowed_mime_types = excluded.allowed_mime_types;

drop policy if exists artisan_application_files_read on storage.objects;
create policy artisan_application_files_read on storage.objects for select to authenticated
using (
  bucket_id = 'artisan-applications'
  and (
    (storage.foldername(name))[1] = auth.uid()::text
    or exists (select 1 from public.profiles p where p.id = auth.uid() and p.is_admin)
  )
);
drop policy if exists artisan_application_files_insert on storage.objects;
create policy artisan_application_files_insert on storage.objects for insert to authenticated
with check (bucket_id = 'artisan-applications' and (storage.foldername(name))[1] = auth.uid()::text);
drop policy if exists artisan_application_files_update on storage.objects;
create policy artisan_application_files_update on storage.objects for update to authenticated
using (bucket_id = 'artisan-applications' and (storage.foldername(name))[1] = auth.uid()::text)
with check (bucket_id = 'artisan-applications' and (storage.foldername(name))[1] = auth.uid()::text);
drop policy if exists artisan_application_files_delete on storage.objects;
create policy artisan_application_files_delete on storage.objects for delete to authenticated
using (bucket_id = 'artisan-applications' and (storage.foldername(name))[1] = auth.uid()::text);

create or replace function public.guard_profile_admin_role()
returns trigger
language plpgsql
set search_path = ''
as $$
begin
  if auth.role() = 'authenticated' then
    if new.is_admin is distinct from old.is_admin then
      raise exception 'Le rôle administrateur ne peut pas être modifié depuis le profil utilisateur';
    end if;
    if auth.uid() = old.id and new.is_artisan is distinct from old.is_artisan and not old.is_admin then
      raise exception 'Le rôle artisan est attribué après validation d’une candidature';
    end if;
  end if;
  return new;
end;
$$;

create or replace function public.upsert_profile(
  p_id uuid,
  p_email text default null,
  p_display_name text default '',
  p_is_artisan boolean default false
)
returns void
language plpgsql
security invoker
set search_path = ''
as $$
begin
  if auth.uid() is null or auth.uid() <> p_id then
    raise exception 'Utilisateur non autorisé';
  end if;
  insert into public.profiles (id, email, display_name)
  values (p_id, p_email, coalesce(p_display_name, ''))
  on conflict (id) do update
  set display_name = coalesce(p_display_name, public.profiles.display_name),
      email = coalesce(p_email, public.profiles.email);
end;
$$;

create or replace function public.handle_new_user()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
begin
  insert into public.profiles (id, email, display_name, is_artisan)
  values (
    new.id,
    new.email,
    coalesce(new.raw_user_meta_data->>'display_name', split_part(new.email, '@', 1)),
    false
  );
  return new;
end;
$$;

revoke all on function public.upsert_profile(uuid,text,text,boolean) from public, anon, authenticated;
grant execute on function public.upsert_profile(uuid,text,text,boolean) to authenticated;
revoke all on function public.handle_new_user() from public, anon, authenticated;
