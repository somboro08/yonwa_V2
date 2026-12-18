create or replace function public.guard_artisan_application_write()
returns trigger
language plpgsql
set search_path = ''
as $$
declare
  request_role text := coalesce(current_setting('request.jwt.claim.role', true), '');
  is_admin boolean := false;
begin
  if request_role <> 'authenticated' then
    return new;
  end if;

  if tg_op = 'UPDATE' then
    select coalesce(p.is_admin, false)
      into is_admin
    from public.profiles p
    where p.id = auth.uid();

    if is_admin then
      -- Administrators may only change review fields. Application content and
      -- ownership remain immutable during moderation.
      if (to_jsonb(new) - array['status','admin_message','reviewed_by','reviewed_at','updated_at'])
         is distinct from
         (to_jsonb(old) - array['status','admin_message','reviewed_by','reviewed_at','updated_at']) then
        raise exception 'L’administration ne peut modifier que les champs de décision';
      end if;
      return new;
    end if;
  end if;

  if tg_op = 'INSERT' then
    if new.user_id <> auth.uid() or new.status <> 'draft' then
      raise exception 'Une candidature doit commencer comme brouillon personnel';
    end if;
  else
    if old.user_id <> auth.uid() or old.status <> 'draft' or new.user_id <> old.user_id then
      raise exception 'Seul un brouillon peut être modifié par son auteur';
    end if;
    if new.reviewed_at is distinct from old.reviewed_at
      or new.reviewed_by is distinct from old.reviewed_by
      or new.admin_message is distinct from old.admin_message then
      raise exception 'Les champs de suivi sont réservés à l’administration';
    end if;
  end if;

  if new.status = 'pending_review' then
    if length(trim(new.activity_name)) < 2
      or length(trim(new.activity_type)) < 2
      or length(trim(new.activity_description)) < 40
      or length(trim(new.manager_full_name)) < 3
      or length(trim(new.manager_phone)) < 6
      or length(trim(new.manager_email)) < 5
      or length(trim(new.business_address)) < 4
      or length(trim(new.city)) < 2
      or length(trim(new.activity_location)) < 4
      or coalesce(new.unit_price_fcfa, 0) <= 0
      or new.identity_document_path is null
      or cardinality(new.media_paths) < 1 then
      raise exception 'Complète les informations, les médias et la pièce d’identité avant l’envoi';
    end if;
    if split_part(new.identity_document_path, '/', 1) <> auth.uid()::text
      or exists (select 1 from unnest(new.media_paths) path where split_part(path, '/', 1) <> auth.uid()::text) then
      raise exception 'Les pièces jointes de cette candidature sont invalides';
    end if;
    new.submitted_at := coalesce(old.submitted_at, now());
    new.current_step := 6;
  end if;
  new.updated_at := now();
  return new;
end;
$$;

revoke all on function public.guard_artisan_application_write() from public, anon, authenticated;
