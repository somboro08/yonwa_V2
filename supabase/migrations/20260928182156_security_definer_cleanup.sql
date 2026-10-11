-- These RPCs already enforce caller ownership. Let their RLS policies enforce
-- row visibility and writes instead of bypassing RLS as SECURITY DEFINER.
alter function public.upsert_profile(uuid,text,text,boolean) security invoker;
alter function public.upsert_profile(uuid,text,text,boolean) set search_path = '';

alter function public.create_experience(text,text,text,text,text,text,uuid,text[],text[],text,text,integer,double precision,double precision) security invoker;
alter function public.create_experience(text,text,text,text,text,text,uuid,text[],text[],text,text,integer,double precision,double precision) set search_path = '';
alter function public.create_experience(text,text,text,text,text,text,uuid,text[],text[],text,text,integer,double precision,double precision,boolean) security invoker;
alter function public.create_experience(text,text,text,text,text,text,uuid,text[],text[],text,text,integer,double precision,double precision,boolean) set search_path = '';

alter function public.create_booking(uuid,text,text,uuid,text,text,integer,timestamptz,integer,text,text,text,text) security invoker;
alter function public.create_booking(uuid,text,text,uuid,text,text,integer,timestamptz,integer,text,text,text,text) set search_path = '';
alter function public.create_booking(uuid,text,text,uuid,text,text,integer,timestamptz,integer,text,text,text,text,uuid) security invoker;
alter function public.create_booking(uuid,text,text,uuid,text,text,integer,timestamptz,integer,text,text,text,text,uuid) set search_path = '';

alter function public.handle_new_user() set search_path = '';
alter function public.update_experience_rating() set search_path = '';
alter function public.touch_immersive_content_counts() set search_path = '';

create or replace function public.get_available_slots(p_artisan_id uuid, p_date date, p_experience_id uuid default null)
returns table(id uuid, title text, start_time time without time zone, end_time time without time zone, slot_date date, recurrence text, day_of_week integer)
language plpgsql
security invoker
set search_path = ''
as $$
begin
  return query
  select ts.id, ts.title, ts.start_time, ts.end_time, ts.slot_date, ts.recurrence, ts.day_of_week
  from public.time_slots ts
  where ts.artisan_id = p_artisan_id
    and ts.is_active = true
    and (
      (ts.recurrence = 'once' and ts.slot_date = p_date)
      or (ts.recurrence = 'weekly' and ts.day_of_week = extract(dow from p_date)::integer
        and (ts.valid_from is null or ts.valid_from <= p_date)
        and (ts.valid_until is null or ts.valid_until >= p_date))
      or (ts.recurrence = 'daily'
        and (ts.valid_from is null or ts.valid_from <= p_date)
        and (ts.valid_until is null or ts.valid_until >= p_date))
    )
    and (p_experience_id is null or ts.experience_id is null or ts.experience_id = p_experience_id)
  order by ts.start_time;
end;
$$;
grant execute on function public.get_available_slots(uuid,date,uuid) to anon, authenticated;

create or replace function public.guard_profile_admin_role()
returns trigger language plpgsql set search_path = '' as $$
begin
  if auth.role() = 'authenticated' and new.is_admin is distinct from old.is_admin then
    raise exception 'Le rôle administrateur ne peut pas être modifié depuis le profil utilisateur';
  end if;
  return new;
end;
$$;
drop trigger if exists guard_profile_admin_role on public.profiles;
create trigger guard_profile_admin_role before update on public.profiles
for each row execute function public.guard_profile_admin_role();
revoke all on function public.guard_profile_admin_role() from public, anon, authenticated;
