-- Return concrete upcoming dates for one-off and recurring artisan slots.
-- A pending or confirmed booking holds that artisan slot for that occurrence.
create or replace function public.get_upcoming_available_slots(
  p_artisan_id uuid,
  p_start_date date default current_date,
  p_days integer default 90,
  p_experience_id uuid default null
)
returns table (
  id uuid,
  artisan_id uuid,
  experience_id uuid,
  title text,
  start_time time without time zone,
  end_time time without time zone,
  slot_date date,
  recurrence text,
  valid_from date,
  valid_until date,
  day_of_week integer,
  is_active boolean,
  created_at timestamp with time zone
)
language sql
stable
security definer
set search_path = ''
as $$
  with date_range as (
    select
      greatest(coalesce(p_start_date, current_date), current_date) as starts_on,
      least(greatest(coalesce(p_days, 90), 1), 180) as day_count
  ), occurrences as (
    select ts.*, dates.occurrence::date as occurrence_date
    from public.time_slots as ts
    cross join date_range as r
    cross join lateral generate_series(
      r.starts_on::timestamp,
      (r.starts_on + r.day_count)::timestamp,
      interval '1 day'
    ) as dates(occurrence)
    where ts.artisan_id = p_artisan_id
      and ts.is_active
      and (p_experience_id is null or ts.experience_id is null or ts.experience_id = p_experience_id)
      and (
        (ts.recurrence = 'once' and ts.slot_date = dates.occurrence::date)
        or (
          ts.recurrence = 'daily'
          and (ts.valid_from is null or ts.valid_from <= dates.occurrence::date)
          and (ts.valid_until is null or ts.valid_until >= dates.occurrence::date)
        )
        or (
          ts.recurrence = 'weekly'
          and ts.day_of_week = extract(dow from dates.occurrence)::integer
          and (ts.valid_from is null or ts.valid_from <= dates.occurrence::date)
          and (ts.valid_until is null or ts.valid_until >= dates.occurrence::date)
        )
      )
  )
  select
    o.id,
    o.artisan_id,
    o.experience_id,
    o.title,
    o.start_time,
    o.end_time,
    o.occurrence_date as slot_date,
    o.recurrence,
    o.valid_from,
    o.valid_until,
    o.day_of_week,
    o.is_active,
    o.created_at
  from occurrences as o
  where not exists (
    select 1
    from public.bookings as b
    where b.time_slot_id = o.id
      and b.date::date = o.occurrence_date
      and lower(b.status) not in ('annulée', 'annulee', 'cancelled', 'canceled', 'rejected')
  )
  order by o.occurrence_date, o.start_time;
$$;

revoke all on function public.get_upcoming_available_slots(uuid, date, integer, uuid) from public;
grant execute on function public.get_upcoming_available_slots(uuid, date, integer, uuid) to anon, authenticated;
