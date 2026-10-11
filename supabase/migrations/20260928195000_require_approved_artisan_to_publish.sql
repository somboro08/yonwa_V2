-- Only an admin-approved artisan profile may own or publish experiences.
drop policy if exists "Un artisan crée ses propres expériences" on public.experiences;
create policy "Un artisan crée ses propres expériences" on public.experiences for insert to authenticated
with check (
  guide_id = auth.uid()
  and exists (select 1 from public.profiles p where p.id = auth.uid() and p.is_artisan = true)
);
drop policy if exists "Un artisan modifie ses propres expériences" on public.experiences;
create policy "Un artisan modifie ses propres expériences" on public.experiences for update to authenticated
using (guide_id = auth.uid() and exists (select 1 from public.profiles p where p.id = auth.uid() and p.is_artisan = true))
with check (guide_id = auth.uid() and exists (select 1 from public.profiles p where p.id = auth.uid() and p.is_artisan = true));
drop policy if exists "Un artisan supprime ses propres expériences" on public.experiences;
create policy "Un artisan supprime ses propres expériences" on public.experiences for delete to authenticated
using (guide_id = auth.uid() and exists (select 1 from public.profiles p where p.id = auth.uid() and p.is_artisan = true));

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
declare result jsonb; v_guide_id uuid;
begin
  if auth.uid() is null then raise exception 'Utilisateur non authentifié'; end if;
  if p_guide_id is not null and p_guide_id <> auth.uid() then raise exception 'Utilisateur non autorisé'; end if;
  if not exists (select 1 from public.profiles p where p.id = auth.uid() and p.is_artisan = true) then
    raise exception 'Une candidature artisan validée est nécessaire pour publier';
  end if;
  v_guide_id := auth.uid();
  insert into public.experiences as exp (
    title,tagline,description,city,category,guide_name,guide_id,images,videos,duration,group_size,
    price_fcfa,latitude,longitude,allow_download,is_active
  ) values (
    trim(p_title),p_tagline,p_description,p_city,p_category,p_guide_name,v_guide_id,p_images,p_videos,
    p_duration,p_group_size,greatest(p_price_fcfa,0),p_latitude,p_longitude,coalesce(p_allow_download,true),true
  ) returning to_jsonb(exp.*) into result;
  return result;
end;
$$;

revoke all on function public.create_experience(text,text,text,text,text,text,uuid,text[],text[],text,text,integer,double precision,double precision) from public,anon,authenticated;
revoke all on function public.create_experience(text,text,text,text,text,text,uuid,text[],text[],text,text,integer,double precision,double precision,boolean) from public,anon,authenticated;
grant execute on function public.create_experience(text,text,text,text,text,text,uuid,text[],text[],text,text,integer,double precision,double precision,boolean) to authenticated;
