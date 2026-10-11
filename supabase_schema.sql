-- ============================================================
-- Schéma Supabase complet pour Béninexpé
-- À exécuter dans l'éditeur SQL de ton projet Supabase.
-- ============================================================

create extension if not exists "uuid-ossp";

-- ─────────────────────────────────────────────────────────────
-- PROFILES — créé automatiquement à l'inscription via trigger
-- ─────────────────────────────────────────────────────────────
create table if not exists profiles (
  id uuid primary key references auth.users(id) on delete cascade,
  display_name text not null default '',
  email text,
  avatar_url text,
  phone text,
  bio text,
  is_artisan boolean not null default false,
  created_at timestamptz default now()
);

alter table profiles enable row level security;
create policy "Profils visibles publiquement" on profiles for select using (true);
create policy "Un utilisateur modifie son propre profil" on profiles for update using (auth.uid() = id);
create policy "Un utilisateur insère son propre profil" on profiles for insert with check (auth.uid() = id);

-- Trigger : créer automatiquement un profil à chaque inscription
create or replace function public.handle_new_user()
returns trigger as $$
begin
  insert into public.profiles (id, email, display_name)
  values (
    new.id,
    new.email,
    coalesce(new.raw_user_meta_data->>'display_name', split_part(new.email, '@', 1))
  );
  return new;
end;
$$ language plpgsql security definer;

drop trigger if exists on_auth_user_created on auth.users;
create trigger on_auth_user_created
  after insert on auth.users
  for each row execute function public.handle_new_user();

-- ─────────────────────────────────────────────────────────────
-- EXPÉRIENCES
-- ─────────────────────────────────────────────────────────────
create table if not exists experiences (
  id uuid primary key default uuid_generate_v4(),
  title text not null,
  tagline text,
  description text,
  city text not null,
  category text not null,
  guide_name text,
  guide_id uuid references profiles(id),
  images text[] not null default '{}',
  videos text[] not null default '{}',
  rating numeric(2,1) default 0,
  review_count integer default 0,
  duration text,
  group_size text,
  price_fcfa integer not null default 0,
  latitude double precision,
  longitude double precision,
  is_active boolean not null default true,
  created_at timestamptz default now()
);

alter table experiences enable row level security;
create policy "Lecture publique des expériences actives" on experiences for select using (is_active = true);
-- Un artisan peut voir toutes ses expériences (y compris inactives)
create policy "Un artisan voit ses propres expériences" on experiences for select using (auth.uid() = guide_id);
create policy "Un artisan crée ses propres expériences" on experiences for insert with check (auth.uid() = guide_id);
create policy "Un artisan modifie ses propres expériences" on experiences for update using (auth.uid() = guide_id);
create policy "Un artisan supprime ses propres expériences" on experiences for delete using (auth.uid() = guide_id);

-- Les administrateurs peuvent gérer toutes les expériences
create policy "Les admins peuvent voir toutes les expériences" on experiences for select using (
  exists (select 1 from profiles where profiles.id = auth.uid() and profiles.is_admin = true)
);
create policy "Les admins peuvent créer toutes les expériences" on experiences for insert with check (
  exists (select 1 from profiles where profiles.id = auth.uid() and profiles.is_admin = true)
);
create policy "Les admins peuvent modifier toutes les expériences" on experiences for update using (
  exists (select 1 from profiles where profiles.id = auth.uid() and profiles.is_admin = true)
);
create policy "Les admins peuvent supprimer toutes les expériences" on experiences for delete using (
  exists (select 1 from profiles where profiles.id = auth.uid() and profiles.is_admin = true)
);

-- ─────────────────────────────────────────────────────────────
-- RÉSERVATIONS
-- ─────────────────────────────────────────────────────────────
create table if not exists bookings (
  id uuid primary key default uuid_generate_v4(),
  experience_id uuid references experiences(id),
  experience_title text,
  experience_image_url text,
  user_id uuid references auth.users(id) not null,
  full_name text not null,
  phone text not null,
  participants integer not null default 1,
  date timestamptz not null,
  total_fcfa integer not null,
  status text not null default 'confirmée',
  note text,
  created_at timestamptz default now()
);

alter table bookings enable row level security;
create policy "Un utilisateur voit ses propres réservations" on bookings for select using (auth.uid() = user_id);
create policy "Un utilisateur crée ses propres réservations" on bookings for insert with check (auth.uid() = user_id);
create policy "Un utilisateur met à jour ses propres réservations" on bookings for update using (auth.uid() = user_id);
-- Un artisan peut voir les réservations faites sur ses expériences
create policy "Un artisan voit les réservations de ses expériences" on bookings for select using (
  exists (select 1 from experiences where experiences.id = bookings.experience_id and experiences.guide_id = auth.uid())
);

-- ─────────────────────────────────────────────────────────────
-- AVIS (REVIEWS)
-- ─────────────────────────────────────────────────────────────
create table if not exists reviews (
  id uuid primary key default uuid_generate_v4(),
  experience_id uuid references experiences(id) on delete cascade not null,
  user_id uuid references auth.users(id) on delete cascade not null,
  rating integer not null check (rating >= 1 and rating <= 5),
  comment text,
  created_at timestamptz default now(),
  unique(user_id, experience_id)
);

alter table reviews enable row level security;
create policy "Avis visibles publiquement" on reviews for select using (true);
create policy "Un utilisateur crée son propre avis" on reviews for insert with check (auth.uid() = user_id);
create policy "Un utilisateur modifie son propre avis" on reviews for update using (auth.uid() = user_id);
create policy "Un utilisateur supprime son propre avis" on reviews for delete using (auth.uid() = user_id);

-- Fonction pour mettre à jour la note moyenne d'une expérience après un avis
create or replace function public.update_experience_rating()
returns trigger as $$
declare
  avg_rating numeric(2,1);
  total_reviews integer;
begin
  select coalesce(avg(rating), 0), count(*) into avg_rating, total_reviews
  from reviews
  where experience_id = coalesce(new.experience_id, old.experience_id);

  update experiences
  set rating = avg_rating, review_count = total_reviews
  where id = coalesce(new.experience_id, old.experience_id);

  return coalesce(new, old);
end;
$$ language plpgsql security definer;

drop trigger if exists on_review_change on reviews;
create trigger on_review_change
  after insert or update or delete on reviews
  for each row execute function public.update_experience_rating();

-- ─────────────────────────────────────────────────────────────
-- HISTORIQUE DE L'ASSISTANT IA
-- ─────────────────────────────────────────────────────────────
create table if not exists chat_messages (
  id uuid primary key default uuid_generate_v4(),
  user_id uuid references auth.users(id) not null,
  role text not null,
  content text not null,
  experience_id uuid references experiences(id),
  timestamp timestamptz not null default now()
);

alter table chat_messages enable row level security;
create policy "Un utilisateur voit son propre historique" on chat_messages for select using (auth.uid() = user_id);
create policy "Un utilisateur écrit son propre historique" on chat_messages for insert with check (auth.uid() = user_id);
create policy "Un utilisateur supprime son propre historique" on chat_messages for delete using (auth.uid() = user_id);

-- ─────────────────────────────────────────────────────────────
-- FAVORIS
-- ─────────────────────────────────────────────────────────────
create table if not exists favorites (
  id uuid primary key default uuid_generate_v4(),
  user_id uuid references auth.users(id) on delete cascade not null,
  experience_id uuid references experiences(id) on delete cascade not null,
  created_at timestamptz default now(),
  unique(user_id, experience_id)
);

alter table favorites enable row level security;
create policy "Un utilisateur voit ses favoris" on favorites for select using (auth.uid() = user_id);
create policy "Un utilisateur gère ses favoris" on favorites for insert with check (auth.uid() = user_id);
create policy "Un utilisateur supprime ses favoris" on favorites for delete using (auth.uid() = user_id);

-- ─────────────────────────────────────────────────────────────
-- COMPTAGE DES RÉSERVATIONS SUR experiences
-- ─────────────────────────────────────────────────────────────
alter table experiences add column if not exists bookings_count integer not null default 0;

create or replace function public.update_experience_bookings_count()
returns trigger as $$
declare
  target_id uuid;
begin
  if tg_op = 'INSERT' then
    target_id := new.experience_id;
  elsif tg_op = 'DELETE' then
    target_id := old.experience_id;
  else
    return coalesce(new, old);
  end if;

  update experiences
  set bookings_count = (select count(*) from bookings where experience_id = target_id)
  where id = target_id;

  return coalesce(new, old);
end;
$$ language plpgsql security definer;

drop trigger if exists on_booking_change on bookings;
create trigger on_booking_change
  after insert or delete on bookings
  for each row execute function public.update_experience_bookings_count();

-- ─────────────────────────────────────────────────────────────
-- INDEX
-- ─────────────────────────────────────────────────────────────
create index if not exists idx_experiences_city on experiences(city);
create index if not exists idx_experiences_category on experiences(category);
create index if not exists idx_experiences_guide on experiences(guide_id);
create index if not exists idx_experiences_active on experiences(is_active);
create index if not exists idx_bookings_user on bookings(user_id);
create index if not exists idx_bookings_experience on bookings(experience_id);
create index if not exists idx_reviews_experience on reviews(experience_id);
create index if not exists idx_reviews_user on reviews(user_id);
create index if not exists idx_chat_user on chat_messages(user_id);
create index if not exists idx_favorites_user on favorites(user_id);

-- ─────────────────────────────────────────────────────────────
-- STORAGE BUCKETS + POLICIES
-- Exécuter dans l'éditeur SQL Supabase (ne pas oublier)
-- ─────────────────────────────────────────────────────────────

-- Crée d'abord les buckets manuellement dans le dashboard Supabase :
--   Storage > New Bucket > name: "avatars" (public, max 5 MB)
--   Storage > New Bucket > name: "experience-images" (public, max 10 MB)
--   Storage > New Bucket > name: "video_immersive" (public, max 100 MB)

-- Bucket "avatars" : tout le monde voit, seul l'authentifié upload dans son dossier
drop policy if exists "avatars_select" on storage.objects;
drop policy if exists "avatars_insert" on storage.objects;
create policy "avatars_select" on storage.objects for select using (bucket_id = 'avatars');
create policy "avatars_insert" on storage.objects for insert with check (
  bucket_id = 'avatars'
  and auth.role() = 'authenticated'
  and (storage.foldername(name))[1] = auth.uid()::text
);

-- Bucket "experience-images" : tout le monde voit, tout authentifié upload
drop policy if exists "exp_images_select" on storage.objects;
drop policy if exists "exp_images_insert" on storage.objects;
create policy "exp_images_select" on storage.objects for select using (bucket_id = 'experience-images');
create policy "exp_images_insert" on storage.objects for insert with check (
  bucket_id = 'experience-images' and auth.role() = 'authenticated'
);

-- Bucket "video_immersive" : tout le monde voit, seuls les admins uploadent/suppriment
-- Note : définir l'utilisateur comme admin via `update auth.users set role = 'admin' where email = '...'`
drop policy if exists "video_immersive_select" on storage.objects;
drop policy if exists "video_immersive_insert" on storage.objects;
drop policy if exists "video_immersive_delete" on storage.objects;
create policy "video_immersive_select" on storage.objects for select using (bucket_id = 'video_immersive');
create policy "video_immersive_insert" on storage.objects for insert with check (
  bucket_id = 'video_immersive'
  and auth.role() = 'authenticated'
  and exists (select 1 from auth.users where id = auth.uid() and raw_user_meta_data->>'is_admin' = 'true')
);
create policy "video_immersive_delete" on storage.objects for delete using (
  bucket_id = 'video_immersive'
  and auth.role() = 'authenticated'
  and exists (select 1 from auth.users where id = auth.uid() and raw_user_meta_data->>'is_admin' = 'true')
);

-- Bucket "immersive-media" : séries immersives (photos & vidéos 9:16)
drop policy if exists "immersive_media_select" on storage.objects;
drop policy if exists "immersive_media_insert" on storage.objects;
drop policy if exists "immersive_media_update" on storage.objects;
drop policy if exists "immersive_media_delete" on storage.objects;
create policy "immersive_media_select" on storage.objects for select using (bucket_id = 'immersive-media');
create policy "immersive_media_insert" on storage.objects for insert with check (
  bucket_id = 'immersive-media' and auth.role() = 'authenticated'
);
create policy "immersive_media_update" on storage.objects for update using (
  bucket_id = 'immersive-media' and auth.role() = 'authenticated'
) with check (
  bucket_id = 'immersive-media' and auth.role() = 'authenticated'
);
create policy "immersive_media_delete" on storage.objects for delete using (
  bucket_id = 'immersive-media' and auth.role() = 'authenticated'
);

-- ─────────────────────────────────────────────────────────────
-- SÉRIES & CONTENUS IMMERSIFS (IMMERSIVE_CONTENTS)
-- ─────────────────────────────────────────────────────────────
create table if not exists immersive_contents (
  id uuid primary key default uuid_generate_v4(),
  artisan_id uuid references profiles(id) on delete cascade not null,
  experience_id uuid references experiences(id) on delete set null,
  title text not null,
  description text,
  media_url text not null,
  media_type text not null default 'video',
  thumbnail_url text,
  duration_seconds integer,
  allow_download boolean not null default true,
  view_count integer not null default 0,
  reaction_count integer not null default 0,
  comment_count integer not null default 0,
  saved_count integer not null default 0,
  created_at timestamptz default now()
);

alter table immersive_contents enable row level security;
create policy "Contenus immersifs visibles publiquement" on immersive_contents for select using (true);
create policy "Un artisan crée ses contenus immersifs" on immersive_contents for insert with check (auth.uid() = artisan_id);
create policy "Un artisan modifie ses contenus immersifs" on immersive_contents for update using (auth.uid() = artisan_id);
create policy "Un artisan supprime ses contenus immersifs" on immersive_contents for delete using (auth.uid() = artisan_id);

-- ─────────────────────────────────────────────────────────────
-- COMMENTAIRES DES CONTENUS IMMERSIFS
-- ─────────────────────────────────────────────────────────────
create table if not exists immersive_comments (
  id uuid primary key default uuid_generate_v4(),
  content_id uuid references immersive_contents(id) on delete cascade not null,
  user_id uuid references auth.users(id) on delete cascade not null,
  author text not null,
  body text not null,
  parent_id uuid references immersive_comments(id) on delete cascade,
  like_count integer not null default 0,
  created_at timestamptz default now()
);

alter table immersive_comments enable row level security;
create policy "Commentaires immersifs visibles publiquement" on immersive_comments for select using (true);
create policy "Un utilisateur publie un commentaire" on immersive_comments for insert with check (auth.uid() = user_id);
create policy "Un utilisateur supprime son commentaire" on immersive_comments for delete using (auth.uid() = user_id);

-- ─────────────────────────────────────────────────────────────
-- LIKES & SAVES IMMERSIFS
-- ─────────────────────────────────────────────────────────────
create table if not exists immersive_likes (
  content_id uuid references immersive_contents(id) on delete cascade not null,
  user_id uuid references auth.users(id) on delete cascade not null,
  created_at timestamptz default now(),
  primary key (content_id, user_id)
);

alter table immersive_likes enable row level security;
create policy "Likes immersifs visibles publiquement" on immersive_likes for select using (true);
create policy "Un utilisateur ajoute un enregistrement" on immersive_likes for insert with check (auth.uid() = user_id);
create policy "Un utilisateur retire son like" on immersive_likes for delete using (auth.uid() = user_id);

