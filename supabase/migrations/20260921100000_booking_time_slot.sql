-- Lie la réservation au créneau choisi dans l'agenda de l'artisan.
drop function if exists public.create_booking(uuid, text, text, uuid, text, text, integer, timestamptz, integer, text, text, text, text);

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
  p_note text default null,
  p_time_slot_id uuid default null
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
  if p_time_slot_id is not null and not exists (
    select 1
    from public.time_slots ts
    join public.experiences e on e.id = p_experience_id and e.guide_id = ts.artisan_id
    where ts.id = p_time_slot_id
      and ts.is_active = true
      and (
        (ts.recurrence = 'once' and ts.slot_date = p_date::date)
        or (ts.recurrence = 'daily' and (ts.valid_from is null or ts.valid_from <= p_date::date) and (ts.valid_until is null or ts.valid_until >= p_date::date))
        or (ts.recurrence = 'weekly' and ts.day_of_week = extract(dow from p_date)::integer and (ts.valid_from is null or ts.valid_from <= p_date::date) and (ts.valid_until is null or ts.valid_until >= p_date::date))
      )
  ) then
    raise exception 'Créneau indisponible pour cette date';
  end if;
  insert into public.bookings (
    experience_id, experience_title, experience_image_url, user_id,
    full_name, phone, participants, date, total_fcfa, status,
    payment_method, payment_status, note, time_slot_id
  ) values (
    p_experience_id, p_experience_title, p_experience_image_url, p_user_id,
    trim(p_full_name), trim(p_phone), p_participants, p_date, p_total_fcfa,
    p_status, p_payment_method, p_payment_status, p_note, p_time_slot_id
  ) returning to_jsonb(bookings.*) into result;
  return result;
end;
$$;

revoke all on function public.create_booking(uuid, text, text, uuid, text, text, integer, timestamptz, integer, text, text, text, text, uuid) from public;
grant execute on function public.create_booking(uuid, text, text, uuid, text, text, integer, timestamptz, integer, text, text, text, text, uuid) to authenticated;
