-- Keep the web/mobile RPCs aligned with the authenticated caller's identity.
create or replace function public.upsert_profile(
  p_id uuid,
  p_email text default null,
  p_display_name text default '',
  p_is_artisan boolean default false
)
returns void
language plpgsql
security definer
set search_path = ''
as $$
begin
  if auth.uid() is null or auth.uid() <> p_id then
    raise exception 'Utilisateur non autorisé';
  end if;
  insert into public.profiles (id, email, display_name, is_artisan)
  values (p_id, p_email, p_display_name, coalesce(p_is_artisan, false))
  on conflict (id) do update
  set display_name = coalesce(p_display_name, public.profiles.display_name),
      email = coalesce(p_email, public.profiles.email),
      is_artisan = coalesce(p_is_artisan, public.profiles.is_artisan);
end;
$$;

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
set search_path = ''
as $$
declare
  result jsonb;
  v_guide_id uuid;
begin
  if auth.uid() is null then
    raise exception 'Utilisateur non authentifié';
  end if;
  if p_guide_id is not null and p_guide_id <> auth.uid() then
    raise exception 'Utilisateur non autorisé';
  end if;
  v_guide_id := auth.uid();

  insert into public.experiences as exp (
    title, tagline, description, city, category, guide_name, guide_id,
    images, videos, duration, group_size, price_fcfa, latitude, longitude,
    allow_download, is_active
  ) values (
    trim(p_title), p_tagline, p_description, p_city, p_category,
    p_guide_name, v_guide_id, p_images, p_videos, p_duration, p_group_size,
    greatest(p_price_fcfa, 0), p_latitude, p_longitude,
    coalesce(p_allow_download, true), true
  ) returning to_jsonb(exp.*) into result;
  return result;
end;
$$;

-- Explicitly grant user RPCs only to authenticated sessions. The legacy
-- create_booking overload without auth.uid() validation stays disabled.
do $$
declare function_row record;
begin
  for function_row in select p.oid::regprocedure as signature
    from pg_proc p join pg_namespace n on n.oid = p.pronamespace
    where n.nspname = 'public' and p.proname = 'create_booking'
  loop
    execute format('revoke all on function %s from public, anon, authenticated', function_row.signature);
  end loop;
end $$;
grant execute on function public.create_booking(uuid,text,text,uuid,text,text,integer,timestamptz,integer,text,text,text,text) to authenticated;
grant execute on function public.create_booking(uuid,text,text,uuid,text,text,integer,timestamptz,integer,text,text,text,text,uuid) to authenticated;

do $$
declare function_row record;
begin
  for function_row in select p.oid::regprocedure as signature
    from pg_proc p join pg_namespace n on n.oid = p.pronamespace
    where n.nspname = 'public' and p.proname = 'create_experience'
  loop
    execute format('revoke all on function %s from public, anon, authenticated', function_row.signature);
  end loop;
end $$;
grant execute on function public.create_experience(text,text,text,text,text,text,uuid,text[],text[],text,text,integer,double precision,double precision) to authenticated;
grant execute on function public.create_experience(text,text,text,text,text,text,uuid,text[],text[],text,text,integer,double precision,double precision,boolean) to authenticated;

revoke all on function public.upsert_profile(uuid,text,text,boolean) from public, anon, authenticated;
grant execute on function public.upsert_profile(uuid,text,text,boolean) to authenticated;

revoke all on function public.handle_new_user() from public, anon, authenticated;
revoke all on function public.touch_immersive_content_counts() from public, anon, authenticated;
revoke all on function public.update_experience_rating() from public, anon, authenticated;
