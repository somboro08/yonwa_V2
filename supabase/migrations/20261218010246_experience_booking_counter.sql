-- Keep a public aggregate counter on experiences without exposing booking rows.
alter table public.experiences
  add column if not exists bookings_count integer not null default 0;

create index if not exists idx_bookings_experience_id
  on public.bookings (experience_id);

update public.experiences e
set bookings_count = (
  select count(*)::integer
  from public.bookings b
  where b.experience_id = e.id
    and lower(coalesce(b.status, '')) not in ('annulée', 'annulee', 'cancelled', 'canceled')
);

create schema if not exists private;
revoke all on schema private from public, anon, authenticated;

create or replace function private.refresh_experience_bookings_count()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
declare
  old_experience_id uuid;
  new_experience_id uuid;
begin
  -- This trigger is only valid for the booking owner or trusted server-side calls.
  if auth.uid() is null then
    if coalesce(current_setting('request.jwt.claim.role', true), '') <> 'service_role' then
      raise exception 'Not authorized to update booking counters';
    end if;
  else
    if tg_op <> 'INSERT' and old.user_id is distinct from auth.uid() then
      raise exception 'Not authorized to update booking counters';
    end if;
    if tg_op <> 'DELETE' and new.user_id is distinct from auth.uid() then
      raise exception 'Not authorized to update booking counters';
    end if;
  end if;

  if tg_op <> 'INSERT' then
    old_experience_id := old.experience_id;
  end if;
  if tg_op <> 'DELETE' then
    new_experience_id := new.experience_id;
  end if;

  if old_experience_id is not null then
    update public.experiences
    set bookings_count = (
      select count(*)::integer
      from public.bookings
      where experience_id = old_experience_id
        and lower(coalesce(status, '')) not in ('annulée', 'annulee', 'cancelled', 'canceled')
    )
    where id = old_experience_id;
  end if;

  if new_experience_id is not null
     and new_experience_id is distinct from old_experience_id then
    update public.experiences
    set bookings_count = (
      select count(*)::integer
      from public.bookings
      where experience_id = new_experience_id
        and lower(coalesce(status, '')) not in ('annulée', 'annulee', 'cancelled', 'canceled')
    )
    where id = new_experience_id;
  end if;

  if tg_op = 'DELETE' then
    return old;
  end if;
  return new;
end;
$$;

revoke all on function private.refresh_experience_bookings_count() from public, anon, authenticated;

drop trigger if exists refresh_experience_bookings_count on public.bookings;
create trigger refresh_experience_bookings_count
after insert or update or delete on public.bookings
for each row execute function private.refresh_experience_bookings_count();
