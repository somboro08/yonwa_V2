-- Notifications personnelles utilisées par les clients Web et Flutter.
create table if not exists public.notifications (
  id uuid primary key default uuid_generate_v4(),
  user_id uuid not null references auth.users(id) on delete cascade,
  type text not null default 'general',
  title text not null,
  body text not null default '',
  action_url text,
  read_at timestamptz,
  created_at timestamptz not null default now()
);

alter table public.notifications enable row level security;

create policy if not exists "Un utilisateur voit ses notifications"
  on public.notifications for select using (auth.uid() = user_id);
create policy if not exists "Un utilisateur marque ses notifications"
  on public.notifications for update using (auth.uid() = user_id)
  with check (auth.uid() = user_id);

create index if not exists idx_notifications_user_created
  on public.notifications(user_id, created_at desc);
