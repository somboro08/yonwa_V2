-- ============================================================
-- Table pour les slides du carousel d'accueil
-- Exécute dans l'éditeur SQL Supabase
-- ============================================================

create table if not exists carousel_slides (
  id uuid primary key default uuid_generate_v4(),
  image_url text not null,
  title text not null,
  subtitle text not null,
  tag text not null,
  sort_order integer not null default 0,
  is_active boolean not null default true,
  created_at timestamptz default now()
);

alter table carousel_slides enable row level security;

-- Lecture publique (Flutter app)
create policy "Lecture publique carousel" on carousel_slides
  for select using (true);

-- Supprimer les anciennes politiques avant de les recréer
drop policy if exists "Insertion authentifiée carousel" on carousel_slides;
drop policy if exists "Modification authentifiée carousel" on carousel_slides;
drop policy if exists "Suppression authentifiée carousel" on carousel_slides;

-- Écriture pour les utilisateurs authentifiés (admin panel)
create policy "Insertion authentifiée carousel" on carousel_slides
  for insert with check (auth.uid() is not null);

create policy "Modification authentifiée carousel" on carousel_slides
  for update using (auth.uid() is not null);

create policy "Suppression authentifiée carousel" on carousel_slides
  for delete using (auth.uid() is not null);

-- Index
create index if not exists idx_carousel_slides_order on carousel_slides(sort_order);

-- ============================================================
-- Configuration du stockage (Supabase Storage) pour le bucket 'images'
-- ============================================================

-- Création du bucket 'images' s'il n'existe pas
insert into storage.buckets (id, name, public)
values ('images', 'images', true)
on conflict (id) do nothing;

-- Suppression des anciennes politiques si existantes
drop policy if exists "Lecture publique images" on storage.objects;
drop policy if exists "Upload images" on storage.objects;
drop policy if exists "Modification images" on storage.objects;
drop policy if exists "Suppression images" on storage.objects;
drop policy if exists "Admin upload images (authenticated)" on storage.objects;

-- Politiques RLS de stockage
-- NOTE : TO authenticated (syntaxe rôle) est plus fiable que auth.role() dans le WITH CHECK
-- Recommandé par le support Supabase pour éviter l'erreur 42501 sur storage.objects

create policy "Lecture publique images"
  on storage.objects for select
  using (bucket_id = 'images');

-- Policy d'upload sans condition sur auth.role() — le TO authenticated garantit que
-- seuls les utilisateurs avec un JWT valide (role=authenticated) peuvent insérer
create policy "Admin upload images (authenticated)"
  on storage.objects
  for insert to authenticated
  with check (bucket_id = 'images');

create policy "Modification images"
  on storage.objects for update
  to authenticated
  using (bucket_id = 'images');

create policy "Suppression images"
  on storage.objects for delete
  to authenticated
  using (bucket_id = 'images');

