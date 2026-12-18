create or replace function public.review_artisan_application(
  p_application_id uuid,
  p_status text,
  p_message text
)
returns public.artisan_applications
language plpgsql
security definer
set search_path = ''
as $$
declare
  reviewer uuid := auth.uid();
  application_row public.artisan_applications%rowtype;
begin
  if reviewer is null or not exists (
    select 1 from public.profiles p where p.id = reviewer and p.is_admin = true
  ) then
    raise exception 'Accès réservé à l’administration';
  end if;

  if p_status not in ('on_hold','approved','rejected') then
    raise exception 'Décision invalide';
  end if;
  if length(trim(coalesce(p_message, ''))) = 0 then
    raise exception 'Ajoute un message pour le candidat';
  end if;

  -- Lock the row before deciding. Repeated clicks or parallel admin requests
  -- must not race against a status change.
  select a.* into application_row
  from public.artisan_applications a
  where a.id = p_application_id
  for update;

  if not found then
    raise exception 'Candidature introuvable';
  end if;

  -- A retry of the exact same decision is idempotent and creates no duplicate
  -- message or notification.
  if application_row.status = p_status then
    return application_row;
  end if;

  if application_row.status not in ('pending_review','on_hold') then
    raise exception 'Cette candidature a déjà été traitée (statut actuel : %)', application_row.status;
  end if;

  update public.artisan_applications a
  set status = p_status,
      admin_message = trim(p_message),
      reviewed_by = reviewer,
      reviewed_at = now(),
      updated_at = now()
  where a.id = p_application_id
  returning a.* into application_row;

  if p_status = 'approved' then
    update public.profiles set is_artisan = true where id = application_row.user_id;
  end if;

  insert into public.artisan_application_messages(application_id, sender_id, body)
  values (application_row.id, reviewer, trim(p_message));

  insert into public.notifications(user_id, type, title, body, data, action_url)
  values (
    application_row.user_id,
    'artisan_application',
    case p_status when 'approved' then 'Candidature validée' when 'rejected' then 'Candidature refusée' else 'Candidature en attente' end,
    trim(p_message),
    jsonb_build_object('application_id', application_row.id, 'status', p_status),
    '/profile?application=' || application_row.id::text
  );

  return application_row;
end;
$$;

revoke all on function public.review_artisan_application(uuid,text,text) from public, anon;
grant execute on function public.review_artisan_application(uuid,text,text) to authenticated;
