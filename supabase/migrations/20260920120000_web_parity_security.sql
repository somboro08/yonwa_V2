-- Web/mobile parity: secure the RPCs used by both clients and expose event cities.
alter table public.events add column if not exists city text;

create or replace function public.create_booking(
  p_experience_id uuid,
  p_experience_title text,
  p_experience_image_url text default null,
  p_user_id uuid default null,
  p_full_name text default '',
  p_phone text default '',
  p_participants integer default 1,
  p_date timestamptz default now(),
  p_total_fcfa integer default 0,
  p_status text default 'pending',
  p_payment_method text default null,
  p_payment_status text default 'pending',
  p_note text default null
)
returns jsonb
language plpgsql
security definer
set search_path = public
as $$
declare
  result jsonb;
begin
  if auth.uid() is null or auth.uid() <> p_user_id then
    raise exception 'Utilisateur non autorisé';
  end if;
  if p_participants < 1 or p_participants > 100 then
    raise exception 'Nombre de participants invalide';
  end if;
  insert into public.bookings (
    experience_id, experience_title, experience_image_url, user_id,
    full_name, phone, participants, date, total_fcfa, status,
    payment_method, payment_status, note
  ) values (
    p_experience_id, p_experience_title, p_experience_image_url, p_user_id,
    trim(p_full_name), trim(p_phone), p_participants, p_date, p_total_fcfa,
    p_status, p_payment_method, p_payment_status, p_note
  ) returning to_jsonb(bookings.*) into result;
  return result;
end;
$$;

revoke all on function public.create_booking(uuid, text, text, uuid, text, text, integer, timestamptz, integer, text, text, text, text) from public;
grant execute on function public.create_booking(uuid, text, text, uuid, text, text, integer, timestamptz, integer, text, text, text, text) to authenticated;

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
  p_longitude double precision default null
)
returns jsonb
language plpgsql
security definer
set search_path = public
as $$
declare
  result jsonb;
begin
  if auth.uid() is null or auth.uid() <> p_guide_id then
    raise exception 'Utilisateur non autorisé';
  end if;
  insert into public.experiences (
    title, tagline, description, city, category, guide_name, guide_id,
    images, videos, duration, group_size, price_fcfa, latitude, longitude
  ) values (
    trim(p_title), p_tagline, p_description, p_city, p_category,
    p_guide_name, p_guide_id, p_images, p_videos, p_duration, p_group_size,
    greatest(p_price_fcfa, 0), p_latitude, p_longitude
  ) returning to_jsonb(experiences.*) into result;
  return result;
end;
$$;

revoke all on function public.create_experience(text, text, text, text, text, text, uuid, text[], text[], text, text, integer, double precision, double precision) from public;
grant execute on function public.create_experience(text, text, text, text, text, text, uuid, text[], text[], text, text, integer, double precision, double precision) to authenticated;
