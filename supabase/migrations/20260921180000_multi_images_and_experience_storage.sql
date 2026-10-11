-- ==============================================================================
-- Migration: Support Multi-Images Upload, Experience Storage Bucket & Policies
-- Date: 2026-09-21
-- ==============================================================================

-- 1. Ensure allow_download column exists on experiences
alter table public.experiences
  add column if not exists allow_download boolean not null default true;

-- 2. Configure Storage Bucket for Experience Images
insert into storage.buckets (id, name, public, file_size_limit, allowed_mime_types)
values (
  'experience-images',
  'experience-images',
  true,
  52428800, -- 50 MB
  array['image/jpeg', 'image/png', 'image/webp', 'image/avif']
)
on conflict (id) do update
set public = excluded.public,
    file_size_limit = excluded.file_size_limit,
    allowed_mime_types = excluded.allowed_mime_types;

-- 3. Storage RLS Policies for experience-images
drop policy if exists "Public read experience-images" on storage.objects;
drop policy if exists "Authenticated insert experience-images" on storage.objects;
drop policy if exists "Authenticated update experience-images" on storage.objects;
drop policy if exists "Authenticated delete experience-images" on storage.objects;

create policy "Public read experience-images"
  on storage.objects for select
  using (bucket_id = 'experience-images');

create policy "Authenticated insert experience-images"
  on storage.objects for insert
  to authenticated
  with check (bucket_id = 'experience-images');

create policy "Authenticated update experience-images"
  on storage.objects for update
  to authenticated
  using (bucket_id = 'experience-images')
  with check (bucket_id = 'experience-images');

create policy "Authenticated delete experience-images"
  on storage.objects for delete
  to authenticated
  using (bucket_id = 'experience-images');

-- 4. Updated create_experience RPC supporting multiple images and allow_download
create or replace function public.create_experience(
  p_title text,
  p_tagline text default null,
  p_description text default null,
  p_city text default '',
  p_category text default 'culture',
  p_guide_name text default null,
  p_guide_id uuid default null,
  p_images text[] default '{}',
  p_videos text[] default '{}',
  p_duration text default null,
  p_group_size text default null,
  p_price_fcfa integer default 0,
  p_latitude double precision default null,
  p_longitude double precision default null,
  p_allow_download boolean default true
)
returns jsonb
language plpgsql
security definer
set search_path = public
as $$
declare
  result jsonb;
  v_guide_id uuid;
begin
  -- Resolve guide_id from auth if not passed or matching
  v_guide_id := coalesce(p_guide_id, auth.uid());

  if auth.uid() is null then
    raise exception 'Utilisateur non authentifié';
  end if;

  insert into public.experiences (
    title, tagline, description, city, category, guide_name, guide_id,
    images, videos, duration, group_size, price_fcfa, latitude, longitude,
    allow_download, is_active
  ) values (
    trim(p_title), p_tagline, p_description, p_city, p_category,
    p_guide_name, v_guide_id, p_images, p_videos, p_duration, p_group_size,
    greatest(p_price_fcfa, 0), p_latitude, p_longitude,
    coalesce(p_allow_download, true), true
  ) returning to_jsonb(experiences.*) into result;

  return result;
end;
$$;

grant execute on function public.create_experience(
  text, text, text, text, text, text, uuid, text[], text[], text, text, integer, double precision, double precision, boolean
) to authenticated;
