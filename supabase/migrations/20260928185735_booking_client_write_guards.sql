create or replace function public.guard_booking_client_write()
returns trigger
language plpgsql
set search_path = ''
as $$
declare
  selected_experience public.experiences%rowtype;
begin
  if auth.role() <> 'authenticated' then
    return coalesce(new, old);
  end if;

  if tg_op = 'INSERT' then
    if auth.uid() is null or new.user_id <> auth.uid() then
      raise exception 'Réservation non autorisée';
    end if;
    if new.status is distinct from 'pending'
      or new.payment_status is distinct from 'pending'
      or new.kkiapay_transaction_id is not null
    then
      raise exception 'Une nouvelle réservation doit être en attente de paiement';
    end if;
    if new.participants < 1 or new.participants > 100 then
      raise exception 'Nombre de participants invalide';
    end if;

    select * into selected_experience
    from public.experiences
    where id = new.experience_id and is_active = true;
    if not found then
      raise exception 'Expérience introuvable ou inactive';
    end if;
    if new.total_fcfa::numeric <> selected_experience.price_fcfa::numeric * new.participants then
      raise exception 'Le prix de la réservation ne correspond pas au catalogue';
    end if;
    new.experience_title := selected_experience.title;
    new.experience_image_url := selected_experience.images[1];

    if new.time_slot_id is not null and not exists (
      select 1 from public.time_slots ts
      where ts.id = new.time_slot_id
        and ts.artisan_id = selected_experience.guide_id
        and (ts.experience_id is null or ts.experience_id = new.experience_id)
        and ts.is_active
        and ts.start_time = new.date::time
        and (
          (ts.recurrence = 'once' and ts.slot_date = new.date::date)
          or (ts.recurrence = 'daily' and (ts.valid_from is null or ts.valid_from <= new.date::date) and (ts.valid_until is null or ts.valid_until >= new.date::date))
          or (ts.recurrence = 'weekly' and ts.day_of_week = extract(dow from new.date)::integer and (ts.valid_from is null or ts.valid_from <= new.date::date) and (ts.valid_until is null or ts.valid_until >= new.date::date))
        )
    ) then
      raise exception 'Créneau indisponible pour cette date';
    end if;
    return new;
  end if;

  if tg_op = 'UPDATE' then
    if old.status <> 'pending'
      or new.status <> 'annulée'
      or (to_jsonb(new) - 'status') is distinct from (to_jsonb(old) - 'status')
    then
      raise exception 'Les clients peuvent uniquement annuler une réservation en attente';
    end if;
    return new;
  end if;

  return coalesce(new, old);
end;
$$;

drop trigger if exists guard_booking_client_write on public.bookings;
create trigger guard_booking_client_write before insert or update on public.bookings
for each row execute function public.guard_booking_client_write();
revoke all on function public.guard_booking_client_write() from public, anon, authenticated;
