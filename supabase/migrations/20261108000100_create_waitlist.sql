-- Yonwa pre-launch waitlist.
create extension if not exists pgcrypto;

create table if not exists public.waitlist_signups (
  id uuid primary key default gen_random_uuid(),
  first_name text not null check (char_length(first_name) between 1 and 80),
  last_name text not null check (char_length(last_name) between 1 and 80),
  email text not null,
  whatsapp text,
  experience text not null,
  wants_updates boolean not null default true,
  created_at timestamptz not null default now()
);

create unique index if not exists waitlist_signups_email_unique
  on public.waitlist_signups (lower(email));

-- Public projection: deliberately excludes email, phone and full surname.
create table if not exists public.waitlist_public (
  id uuid primary key references public.waitlist_signups(id) on delete cascade,
  first_name text not null,
  last_initial text not null,
  created_at timestamptz not null default now()
);

alter table public.waitlist_signups enable row level security;
alter table public.waitlist_public enable row level security;

revoke all on public.waitlist_signups from anon, authenticated;
revoke all on public.waitlist_public from anon, authenticated;
grant select on public.waitlist_public to anon, authenticated;

drop policy if exists "Anyone can read public waitlist names" on public.waitlist_public;
create policy "Anyone can read public waitlist names"
  on public.waitlist_public for select to anon, authenticated using (true);

-- Keep signup data server-only; inserts are made by the Edge Function using service_role.
do $$
begin
  if not exists (
    select 1 from pg_publication_tables
    where pubname = 'supabase_realtime'
      and schemaname = 'public'
      and tablename = 'waitlist_public'
  ) then
    alter publication supabase_realtime add table public.waitlist_public;
  end if;
exception when undefined_object then
  raise notice 'supabase_realtime publication not found; enable Realtime for waitlist_public in Supabase dashboard.';
end $$;
