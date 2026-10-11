-- Client booking requests may select a slot, but the server owns price and status.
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
security invoker
set search_path = ''
as $$
declare
  result jsonb;
  selected_experience public.experiences%rowtype;
begin
  if auth.uid() is null or auth.uid() <> p_user_id then
    raise exception 'Utilisateur non autorisé';
  end if;
  if p_participants < 1 or p_participants > 100 then
    raise exception 'Nombre de participants invalide';
  end if;
  if p_date is null then
    raise exception 'La date de réservation est obligatoire';
  end if;

  select * into selected_experience
  from public.experiences
  where id = p_experience_id and is_active = true;
  if not found then
    raise exception 'Expérience introuvable ou inactive';
  end if;
  if p_total_fcfa::numeric <> selected_experience.price_fcfa::numeric * p_participants then
    raise exception 'Le prix de la réservation ne correspond plus au catalogue';
  end if;

  if p_time_slot_id is not null and not exists (
    select 1
    from public.time_slots ts
    where ts.id = p_time_slot_id
      and ts.artisan_id = selected_experience.guide_id
      and (ts.experience_id is null or ts.experience_id = p_experience_id)
      and ts.is_active = true
      and ts.start_time = p_date::time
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
    selected_experience.id,
    selected_experience.title,
    selected_experience.images[1],
    auth.uid(),
    trim(coalesce(p_full_name, '')),
    trim(coalesce(p_phone, '')),
    p_participants,
    p_date,
    (selected_experience.price_fcfa::numeric * p_participants)::integer,
    'pending',
    p_payment_method,
    'pending',
    p_note,
    p_time_slot_id
  ) returning to_jsonb(bookings.*) into result;
  return result;
end;
$$;

-- Current clients always include p_time_slot_id (which may be null). Disable
-- the legacy overloads so they cannot skip catalog price/slot validation.
revoke all on function public.create_booking(uuid,text,text,uuid,text,text,integer,timestamptz,integer,text,text,text,text) from public, anon, authenticated;
revoke all on function public.create_booking(uuid,text,uuid,text,text,timestamptz,integer,text,integer,text,text,text,text) from public, anon, authenticated;
revoke all on function public.create_booking(uuid,text,text,uuid,text,text,integer,timestamptz,integer,text,text,text,text,uuid) from public, anon;
grant execute on function public.create_booking(uuid,text,text,uuid,text,text,integer,timestamptz,integer,text,text,text,text,uuid) to authenticated;
