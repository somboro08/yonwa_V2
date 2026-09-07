-- ============================================================
-- Migration: Events system for yonva
-- ============================================================

-- ─────────────────────────────────────────────────────────────
-- ÉVÉNEMENTS
-- ─────────────────────────────────────────────────────────────
create table if not exists events (
  id uuid primary key default uuid_generate_v4(),
  title text not null,
  subtitle text,
  description text,
  explanation text,
  poster_url text,
  event_date timestamptz,
  is_active boolean not null default true,
  created_at timestamptz default now()
);

alter table events enable row level security;
create policy if not exists "Lecture publique des événements actifs" on events for select using (is_active = true);
create policy if not exists "Un admin crée un événement" on events for insert with check (
  exists (select 1 from profiles where profiles.id = auth.uid() and profiles.is_admin = true)
);
create policy if not exists "Un admin modifie un événement" on events for update using (
  exists (select 1 from profiles where profiles.id = auth.uid() and profiles.is_admin = true)
);
create policy if not exists "Un admin supprime un événement" on events for delete using (
  exists (select 1 from profiles where profiles.id = auth.uid() and profiles.is_admin = true)
);

-- ─────────────────────────────────────────────────────────────
-- MÉDIA DES ÉVÉNEMENTS (images + vidéos)
-- ─────────────────────────────────────────────────────────────
create table if not exists event_media (
  id uuid primary key default uuid_generate_v4(),
  event_id uuid references events(id) on delete cascade not null,
  media_url text not null,
  media_type text not null default 'image' check (media_type in ('image', 'video')),
  title text,
  year integer,
  order_index integer not null default 0,
  created_at timestamptz default now()
);

alter table event_media enable row level security;
create policy if not exists "Lecture publique des médias événements" on event_media for select using (true);
create policy if not exists "Un admin ajoute un média" on event_media for insert with check (
  exists (select 1 from profiles where profiles.id = auth.uid() and profiles.is_admin = true)
);
create policy if not exists "Un admin modifie un média" on event_media for update using (
  exists (select 1 from profiles where profiles.id = auth.uid() and profiles.is_admin = true)
);
create policy if not exists "Un admin supprime un média" on event_media for delete using (
  exists (select 1 from profiles where profiles.id = auth.uid() and profiles.is_admin = true)
);

create index if not exists idx_event_media_event on event_media(event_id);
create index if not exists idx_event_media_year on event_media(year);

-- ─────────────────────────────────────────────────────────────
-- COMMENTAIRES DES ÉVÉNEMENTS
-- ─────────────────────────────────────────────────────────────
create table if not exists event_comments (
  id uuid primary key default uuid_generate_v4(),
  event_id uuid references events(id) on delete cascade not null,
  user_id uuid references auth.users(id) on delete cascade not null,
  content text not null,
  created_at timestamptz default now()
);

alter table event_comments enable row level security;
create policy if not exists "Lecture publique des commentaires" on event_comments for select using (true);
create policy if not exists "Un utilisateur commente" on event_comments for insert with check (auth.uid() = user_id);
create policy if not exists "Un utilisateur modifie son commentaire" on event_comments for update using (auth.uid() = user_id);
create policy if not exists "Un utilisateur supprime son commentaire" on event_comments for delete using (auth.uid() = user_id);

create index if not exists idx_event_comments_event on event_comments(event_id);

-- ─────────────────────────────────────────────────────────────
-- FAVORIS ÉVÉNEMENTS
-- ─────────────────────────────────────────────────────────────
create table if not exists event_favorites (
  id uuid primary key default uuid_generate_v4(),
  user_id uuid references auth.users(id) on delete cascade not null,
  event_id uuid references events(id) on delete cascade not null,
  created_at timestamptz default now(),
  unique(user_id, event_id)
);

alter table event_favorites enable row level security;
create policy if not exists "Un utilisateur voit ses favoris événements" on event_favorites for select using (auth.uid() = user_id);
create policy if not exists "Un utilisateur ajoute un favori événement" on event_favorites for insert with check (auth.uid() = user_id);
create policy if not exists "Un utilisateur supprime un favori événement" on event_favorites for delete using (auth.uid() = user_id);

create index if not exists idx_event_favorites_user on event_favorites(user_id);
create index if not exists idx_event_favorites_event on event_favorites(event_id);

-- ─────────────────────────────────────────────────────────────
-- LIKES ÉVÉNEMENTS
-- ─────────────────────────────────────────────────────────────
create table if not exists event_likes (
  id uuid primary key default uuid_generate_v4(),
  user_id uuid references auth.users(id) on delete cascade not null,
  event_id uuid references events(id) on delete cascade not null,
  media_id uuid references event_media(id) on delete cascade,
  created_at timestamptz default now(),
  unique(user_id, event_id, media_id)
);

alter table event_likes enable row level security;
create policy if not exists "Un utilisateur voit ses likes" on event_likes for select using (auth.uid() = user_id);
create policy if not exists "Un utilisateur like" on event_likes for insert with check (auth.uid() = user_id);
create policy if not exists "Un utilisateur unlike" on event_likes for delete using (auth.uid() = user_id);
create policy if not exists "Compteur de likes public" on event_likes for select using (true);

create index if not exists idx_event_likes_event on event_likes(event_id);
create index if not exists idx_event_likes_media on event_likes(media_id);

-- ─────────────────────────────────────────────────────────────
-- STORAGE BUCKET : event-media
-- ─────────────────────────────────────────────────────────────
insert into storage.buckets (id, name, public) values ('event-media', 'event-media', true) on conflict (id) do nothing;

-- Lecture publique
create policy if not exists "Lecture publique event-media"
  on storage.objects for select using (bucket_id = 'event-media');

-- Insert admin seulement
create policy if not exists "Upload event-media admin"
  on storage.objects for insert with check (
    bucket_id = 'event-media'
    and auth.role() = 'authenticated'
    and exists (
      select 1 from profiles
      where profiles.id = auth.uid()
      and profiles.is_admin = true
    )
  );

-- Delete admin seulement
create policy if not exists "Delete event-media admin"
  on storage.objects for delete using (
    bucket_id = 'event-media'
    and auth.role() = 'authenticated'
    and exists (
      select 1 from profiles
      where profiles.id = auth.uid()
      and profiles.is_admin = true
    )
  );
