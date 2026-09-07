-- ============================================================
-- Migration: Initial schema for yonva (Béninexpé)
-- ============================================================

create extension if not exists "uuid-ossp";

-- ─────────────────────────────────────────────────────────────
-- PROFILES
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
create policy if not exists "Profils visibles publiquement" on profiles for select using (true);
create policy if not exists "Un utilisateur modifie son propre profil" on profiles for update using (auth.uid() = id);
create policy if not exists "Un utilisateur insère son propre profil" on profiles for insert with check (auth.uid() = id);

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

-- RPC : créer/modifier son profil (contourne RLS pour le insert initial)
create or replace function public.upsert_profile(
  p_id uuid,
  p_email text default null,
  p_display_name text default '',
  p_is_artisan boolean default false
)
returns void
language plpgsql security definer
as $$
begin
  insert into public.profiles (id, email, display_name, is_artisan)
  values (p_id, p_email, p_display_name, p_is_artisan)
  on conflict (id) do update
  set display_name = coalesce(p_display_name, profiles.display_name),
      email = coalesce(p_email, profiles.email),
      is_artisan = coalesce(p_is_artisan, profiles.is_artisan);
end;
$$;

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
create policy if not exists "Lecture publique des expériences actives" on experiences for select using (is_active = true);
create policy if not exists "Un artisan crée ses propres expériences" on experiences for insert with check (auth.uid() = guide_id);
create policy if not exists "Un artisan modifie ses propres expériences" on experiences for update using (auth.uid() = guide_id);
create policy if not exists "Un artisan supprime ses propres expériences" on experiences for delete using (auth.uid() = guide_id);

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
  payment_method text,
  payment_status text default 'pending',
  note text,
  created_at timestamptz default now()
);

alter table bookings enable row level security;
create policy if not exists "Un utilisateur voit ses propres réservations" on bookings for select using (auth.uid() = user_id);
create policy if not exists "Un utilisateur crée ses propres réservations" on bookings for insert with check (auth.uid() = user_id);
create policy if not exists "Un utilisateur met à jour ses propres réservations" on bookings for update using (auth.uid() = user_id);
create policy if not exists "Un artisan voit les réservations de ses expériences" on bookings for select using (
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
create policy if not exists "Avis visibles publiquement" on reviews for select using (true);
create policy if not exists "Un utilisateur crée son propre avis" on reviews for insert with check (auth.uid() = user_id);
create policy if not exists "Un utilisateur modifie son propre avis" on reviews for update using (auth.uid() = user_id);
create policy if not exists "Un utilisateur supprime son propre avis" on reviews for delete using (auth.uid() = user_id);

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
create policy if not exists "Un utilisateur voit son propre historique" on chat_messages for select using (auth.uid() = user_id);
create policy if not exists "Un utilisateur écrit son propre historique" on chat_messages for insert with check (auth.uid() = user_id);
create policy if not exists "Un utilisateur supprime son propre historique" on chat_messages for delete using (auth.uid() = user_id);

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
create policy if not exists "Un utilisateur voit ses favoris" on favorites for select using (auth.uid() = user_id);
create policy if not exists "Un utilisateur gère ses favoris" on favorites for insert with check (auth.uid() = user_id);
create policy if not exists "Un utilisateur supprime ses favoris" on favorites for delete using (auth.uid() = user_id);

-- ─────────────────────────────────────────────────────────────
-- INDEX
-- ─────────────────────────────────────────────────────────────
-- RPC : créer une expérience (contourne RLS pour l'insert)
create or replace function public.create_experience(
  p_title text,
  p_tagline text default null,
  p_description text default null,
  p_city text,
  p_category text,
  p_guide_name text default null,
  p_guide_id uuid,
  p_images text[] default '{}',
  p_videos text[] default '{}',
  p_duration text default null,
  p_group_size text default null,
  p_price_fcfa integer default 0,
  p_latitude double precision default null,
  p_longitude double precision default null
)
returns jsonb
language plpgsql security definer
as $$
declare
  result jsonb;
begin
  insert into public.experiences (
    title, tagline, description, city, category,
    guide_name, guide_id, images, videos,
    duration, group_size, price_fcfa, latitude, longitude
  ) values (
    p_title, p_tagline, p_description, p_city, p_category,
    p_guide_name, p_guide_id, p_images, p_videos,
    p_duration, p_group_size, p_price_fcfa, p_latitude, p_longitude
  )
  returning to_jsonb(experiences.*) into result;
  return result;
end;
$$;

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
-- STORAGE : buckets et policies
-- ─────────────────────────────────────────────────────────────
insert into storage.buckets (id, name, public) values ('avatars', 'avatars', true) on conflict (id) do nothing;
insert into storage.buckets (id, name, public) values ('experience-images', 'experience-images', true) on conflict (id) do nothing;

-- Policy : tout le monde peut lire les fichiers des deux buckets
create policy if not exists "Lecture publique avatars"
  on storage.objects for select using (bucket_id = 'avatars');
create policy if not exists "Lecture publique experience-images"
  on storage.objects for select using (bucket_id = 'experience-images');

-- Policy : les utilisateurs authentifiés peuvent uploader dans leurs dossiers
create policy if not exists "Upload avatars"
  on storage.objects for insert with check (
    bucket_id = 'avatars' and auth.role() = 'authenticated'
  );
create policy if not exists "Upload experience-images"
  on storage.objects for insert with check (
    bucket_id = 'experience-images' and auth.role() = 'authenticated'
  );

-- ─────────────────────────────────────────────────────────────
-- RPC : créer une réservation (contourne RLS)
-- ─────────────────────────────────────────────────────────────
create or replace function public.create_booking(
  p_experience_id uuid,
  p_experience_title text,
  p_experience_image_url text default null,
  p_user_id uuid,
  p_full_name text,
  p_phone text,
  p_participants integer default 1,
  p_date timestamptz,
  p_total_fcfa integer,
  p_status text default 'en attente',
  p_payment_method text default null,
  p_payment_status text default 'pending',
  p_note text default null
)
returns jsonb
language plpgsql security definer
as $$
declare
  result jsonb;
begin
  insert into public.bookings (
    experience_id, experience_title, experience_image_url,
    user_id, full_name, phone, participants,
    date, total_fcfa, status, payment_method, payment_status, note
  ) values (
    p_experience_id, p_experience_title, p_experience_image_url,
    p_user_id, p_full_name, p_phone, p_participants,
    p_date, p_total_fcfa, p_status, p_payment_method, p_payment_status, p_note
  )
  returning to_jsonb(bookings.*) into result;
  return result;
end;
$$;

-- ─────────────────────────────────────────────────────────────
-- CHAT (VOYAGEUR <-> ARTISAN)
-- ─────────────────────────────────────────────────────────────
create table if not exists conversations (
  id uuid primary key default uuid_generate_v4(),
  booking_id uuid references bookings(id),
  experience_id uuid references experiences(id),
  experience_title text not null,
  participant_one uuid references auth.users(id) not null,
  participant_two uuid references auth.users(id) not null,
  participant_two_name text,
  participant_two_avatar text,
  last_message text,
  last_message_at timestamptz,
  created_at timestamptz default now()
);

create table if not exists messages (
  id uuid primary key default uuid_generate_v4(),
  conversation_id uuid references conversations(id) on delete cascade,
  sender_id uuid references auth.users(id) not null,
  content text not null,
  created_at timestamptz default now()
);

alter table conversations enable row level security;
alter table messages enable row level security;

create policy if not exists "Un utilisateur voit ses conversations" on conversations for select using (auth.uid() = participant_one or auth.uid() = participant_two);
create policy if not exists "Un utilisateur insère une conversation" on conversations for insert with check (auth.uid() = participant_one or auth.uid() = participant_two);
create policy if not exists "Un utilisateur met à jour une conversation" on conversations for update using (auth.uid() = participant_one or auth.uid() = participant_two);

create policy if not exists "Un utilisateur voit les messages de ses conversations" on messages for select using (
  exists (select 1 from conversations c where c.id = messages.conversation_id and (c.participant_one = auth.uid() or c.participant_two = auth.uid()))
);
create policy if not exists "Un utilisateur envoie un message" on messages for insert with check (auth.uid() = sender_id);

create index if not exists idx_conversations_participants on conversations(participant_one, participant_two);
create index if not exists idx_messages_conversation on messages(conversation_id);
