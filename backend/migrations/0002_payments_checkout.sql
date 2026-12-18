-- Réservation et règlement de paiement pour le backend Go.
--  * book_ticket_v2 : comme book_ticket, avec trois modes (simulated | pending | cash)
--    et une idempotence valable pour tous les modes ;
--  * api_settle_booking_payment / api_settle_participant_payment : règlement atomique,
--    idempotent, sous verrou de ligne ; émettent les tickets ;
--  * api_expire_pending_bookings : libère les créneaux des paiements jamais finalisés.
-- Toutes ces fonctions sont réservées au rôle service_role.

create or replace function public.is_slot_held(p_slot_id uuid, p_date date, p_ignore_booking uuid default null)
returns boolean
language sql
stable
security definer
set search_path = ''
as $$
  select exists (
    select 1
    from public.bookings b
    where b.time_slot_id = p_slot_id
      and (b.date at time zone 'UTC')::date = p_date
      and b.id is distinct from p_ignore_booking
      and lower(b.status) not in ('annulée', 'annulee', 'cancelled', 'canceled', 'rejected')
      and not (
        b.status = 'pending'
        and lower(coalesce(b.payment_method, '')) not in ('cash', 'espèces', 'especes', 'cash_on_site')
        and coalesce(b.payment_status, 'pending') = 'pending'
        and b.created_at < now() - interval '15 minutes'
      )
  );
$$;
revoke all on function public.is_slot_held(uuid, date, uuid) from public, anon, authenticated;

create or replace function public.book_ticket_v2(
  p_user_id uuid,
  p_experience_id uuid,
  p_quantity integer,
  p_date date,
  p_time_slot_id uuid,
  p_full_name text,
  p_phone text,
  p_mode text,                      -- simulated | pending | cash
  p_provider text default null,     -- fournisseur de paiement (mode pending)
  p_coupon_code text default null,
  p_request_id uuid default null,
  p_quote_only boolean default false
)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_experience public.experiences%rowtype;
  v_slot public.time_slots%rowtype;
  v_coupon public.coupons%rowtype;
  v_booking public.bookings%rowtype;
  v_local_now timestamp := now() at time zone 'Africa/Porto-Novo';
  v_wall timestamp;
  v_amount integer;
  v_cash boolean := p_mode = 'cash';
  v_paid boolean := p_mode = 'simulated';
  v_reference text;
  v_code text := nullif(upper(trim(coalesce(p_coupon_code, ''))), '');
begin
  perform set_config('request.jwt.claim.role', 'service_role', true);
  if p_mode is null or p_mode not in ('simulated', 'pending', 'cash') then
    raise exception 'Mode de paiement invalide';
  end if;
  if p_mode = 'pending' and nullif(trim(coalesce(p_provider, '')), '') is null then
    raise exception 'Fournisseur de paiement manquant';
  end if;
  if p_quantity is null or p_quantity < 1 or p_quantity > 20 then
    raise exception 'Nombre de tickets invalide';
  end if;

  if p_request_id is not null and not p_quote_only then
    v_reference := case p_mode when 'cash' then 'CASH-' when 'pending' then 'PEND-' else 'SIM-' end || p_request_id::text;
    perform pg_advisory_xact_lock(hashtextextended(v_reference, 0));
    select * into v_booking from public.bookings
    where user_id = p_user_id
      and kkiapay_transaction_id in ('CASH-' || p_request_id::text, 'PEND-' || p_request_id::text, 'SIM-' || p_request_id::text);
    if found then
      return jsonb_build_object('booking_id', v_booking.id, 'amount', v_booking.total_fcfa, 'replayed', true,
                                'status', v_booking.status);
    end if;
  end if;

  select * into v_experience from public.experiences where id = p_experience_id and is_active;
  if not found then
    raise exception 'Expérience introuvable ou inactive';
  end if;

  v_amount := v_experience.price_fcfa * p_quantity;
  if v_amount <= 0 then
    raise exception 'Prix de réservation invalide';
  end if;

  if v_code is not null then
    select * into v_coupon from public.coupons where code = v_code for update;
    if not found
      or (v_coupon.expires_at is not null and v_coupon.expires_at <= now())
      or v_coupon.max_uses is null
      or coalesce(v_coupon.current_uses, 0) >= v_coupon.max_uses
      or coalesce(v_coupon.discount_value, 0) <= 0
    then
      raise exception 'Code promo invalide ou expiré';
    end if;
    if v_coupon.discount_type = 'PERCENT' and v_coupon.discount_value <= 100 then
      v_amount := round(v_amount * (1 - v_coupon.discount_value / 100));
    elsif v_coupon.discount_type = 'FIXED' then
      v_amount := greatest(0, round(v_amount - v_coupon.discount_value));
    else
      raise exception 'Type de code promo non pris en charge';
    end if;
  end if;

  if v_cash then
    v_amount := v_amount - (v_amount % p_quantity);
  end if;
  if v_amount <= 0 then
    raise exception 'Le montant après réduction doit être supérieur à zéro';
  end if;

  if p_quote_only then
    return jsonb_build_object('amount', v_amount);
  end if;

  if length(trim(coalesce(p_full_name, ''))) < 2 or length(trim(coalesce(p_phone, ''))) < 8 then
    raise exception 'Nom ou téléphone invalide';
  end if;
  if p_date is null or p_date < v_local_now::date then
    raise exception 'La date choisie est passée';
  end if;

  if p_time_slot_id is null then
    if exists (
      select 1 from public.time_slots ts
      where ts.artisan_id = v_experience.guide_id
        and ts.is_active
        and (ts.experience_id is null or ts.experience_id = p_experience_id)
        and (ts.recurrence <> 'once' or ts.slot_date >= v_local_now::date)
        and (ts.valid_until is null or ts.valid_until >= v_local_now::date)
    ) then
      raise exception 'Choisis un créneau';
    end if;
    v_wall := p_date::timestamp;
  else
    perform pg_advisory_xact_lock(hashtextextended(p_time_slot_id::text || p_date::text, 0));
    select * into v_slot from public.time_slots
    where id = p_time_slot_id
      and artisan_id = v_experience.guide_id
      and (experience_id is null or experience_id = p_experience_id)
      and is_active;
    if not found or not (
      (v_slot.recurrence = 'once' and v_slot.slot_date = p_date)
      or (
        v_slot.recurrence in ('daily', 'weekly')
        and (v_slot.recurrence = 'daily' or v_slot.day_of_week = extract(dow from p_date)::integer)
        and (v_slot.valid_from is null or v_slot.valid_from <= p_date)
        and (v_slot.valid_until is null or v_slot.valid_until >= p_date)
      )
    ) then
      raise exception 'Créneau indisponible pour cette date';
    end if;
    v_wall := p_date + v_slot.start_time;
    if v_wall <= v_local_now then
      raise exception 'Ce créneau est déjà passé';
    end if;
    if public.is_slot_held(p_time_slot_id, p_date) then
      raise exception 'Ce créneau vient d’être pris. Choisis-en un autre.';
    end if;
  end if;

  insert into public.bookings (
    experience_id, experience_title, experience_image_url, user_id,
    full_name, phone, participants, date, total_fcfa, status,
    payment_method, payment_status, time_slot_id, kkiapay_transaction_id
  ) values (
    v_experience.id, v_experience.title, v_experience.images[1], p_user_id,
    trim(p_full_name), trim(p_phone), p_quantity, v_wall at time zone 'UTC', v_amount,
    case when v_paid then 'paid' else 'pending' end,
    case when v_cash then 'cash' when v_paid then 'kkiapay' else lower(trim(p_provider)) end,
    case when v_paid then 'simulated' else 'pending' end,
    p_time_slot_id, v_reference
  ) returning * into v_booking;

  if v_code is not null then
    update public.coupons set current_uses = coalesce(current_uses, 0) + 1 where id = v_coupon.id;
  end if;

  if v_paid then
    perform public.issue_booking_tickets(v_booking.id);
  end if;

  return jsonb_build_object('booking_id', v_booking.id, 'amount', v_amount, 'replayed', false, 'status', v_booking.status);
end;
$$;

create or replace function public.api_settle_booking_payment(
  p_booking_id uuid,
  p_user_id uuid,            -- propriétaire attendu (null : règlement par webhook)
  p_ref text,                -- référence de transaction du fournisseur
  p_amount integer,
  p_simulated boolean default false
)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_booking public.bookings%rowtype;
  v_local_now timestamp := now() at time zone 'Africa/Porto-Novo';
  v_date date;
begin
  perform set_config('request.jwt.claim.role', 'service_role', true);
  if p_ref is null or length(trim(p_ref)) < 3 then
    raise exception 'Référence de paiement manquante';
  end if;

  select * into v_booking from public.bookings where id = p_booking_id for update;
  if not found or (p_user_id is not null and v_booking.user_id <> p_user_id) then
    raise exception 'Réservation introuvable ou non autorisée';
  end if;

  if v_booking.status = 'paid' then
    if v_booking.kkiapay_transaction_id = p_ref then
      return jsonb_build_object('booking_id', v_booking.id, 'amount', v_booking.total_fcfa, 'replayed', true);
    end if;
    raise exception 'Cette réservation est déjà réglée';
  end if;
  if lower(v_booking.status) not in ('pending', 'en attente', 'confirmée', 'confirmee') then
    raise exception 'Cette réservation ne peut plus être réglée';
  end if;
  if lower(coalesce(v_booking.payment_method, '')) in ('cash', 'espèces', 'especes', 'cash_on_site') then
    raise exception 'Cette réservation se règle en espèces sur place';
  end if;
  if p_amount is distinct from v_booking.total_fcfa then
    raise exception 'Le montant ne correspond pas à la réservation';
  end if;

  v_date := (v_booking.date at time zone 'UTC')::date;
  if v_booking.time_slot_id is not null then
    perform pg_advisory_xact_lock(hashtextextended(v_booking.time_slot_id::text || v_date::text, 0));
    if public.is_slot_held(v_booking.time_slot_id, v_date, v_booking.id) then
      raise exception 'Ce créneau a été pris entre-temps';
    end if;
  end if;

  update public.bookings
  set status = 'paid',
      payment_status = case when p_simulated then 'simulated' else 'success' end,
      kkiapay_transaction_id = p_ref
  where id = v_booking.id;
  perform public.issue_booking_tickets(v_booking.id);

  return jsonb_build_object('booking_id', v_booking.id, 'amount', v_booking.total_fcfa, 'replayed', false);
end;
$$;

create or replace function public.api_settle_participant_payment(
  p_token uuid,
  p_payer uuid,
  p_ref text,
  p_amount integer
)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_link public.booking_payment_links%rowtype;
  v_booking public.bookings%rowtype;
  v_all_paid boolean;
  v_count integer;
begin
  perform set_config('request.jwt.claim.role', 'service_role', true);
  select * into v_link from public.booking_payment_links where token = p_token for update;
  if not found then
    raise exception 'Lien de paiement invalide';
  end if;
  select * into v_booking from public.bookings where id = v_link.booking_id for update;
  if not found then
    raise exception 'Réservation introuvable';
  end if;

  if v_link.status = 'paid' then
    if v_link.kkiapay_transaction_id = p_ref then
      return jsonb_build_object('booking_id', v_link.booking_id, 'participant_index', v_link.participant_index,
                                'amount', v_link.amount_fcfa, 'replayed', true);
    end if;
    raise exception 'Cette place a déjà été payée';
  end if;
  if v_link.status <> 'pending' then
    raise exception 'Cette place ne peut plus être réglée';
  end if;
  if lower(v_booking.status) in ('annulée', 'annulee', 'cancelled', 'canceled', 'rejected') then
    raise exception 'Cette réservation est annulée';
  end if;
  if p_amount is distinct from v_link.amount_fcfa then
    raise exception 'Le montant ne correspond pas à cette place';
  end if;

  update public.booking_payment_links
  set status = 'paid', payer_user_id = p_payer, kkiapay_transaction_id = p_ref, paid_at = now()
  where id = v_link.id;

  select count(*), bool_and(status = 'paid') into v_count, v_all_paid
  from public.booking_payment_links where booking_id = v_booking.id;
  v_all_paid := v_count >= v_booking.participants and coalesce(v_all_paid, false);

  update public.bookings
  set payment_status = case when v_all_paid then 'success' else 'partial' end,
      status = case when v_all_paid then 'paid' else status end
  where id = v_booking.id;

  insert into public.tickets (booking_id, experience_id, purchaser_user_id, ticket_code, qr_token, status, ticket_type)
  values (v_booking.id, v_booking.experience_id, coalesce(p_payer, v_booking.user_id),
          'YON-' || upper(substr(replace(v_booking.id::text, '-', ''), 1, 6)) || '-' || v_link.participant_index,
          gen_random_uuid()::text, 'VALID', 'PAID')
  on conflict (ticket_code) do nothing;

  return jsonb_build_object('booking_id', v_booking.id, 'participant_index', v_link.participant_index,
                            'amount', v_link.amount_fcfa, 'replayed', false, 'all_paid', v_all_paid);
end;
$$;

create or replace function public.api_expire_pending_bookings(p_older_than interval default interval '15 minutes')
returns integer
language plpgsql
security definer
set search_path = ''
as $$
declare v_count integer;
begin
  perform set_config('request.jwt.claim.role', 'service_role', true);
  update public.bookings
  set status = 'cancelled', payment_status = 'expired'
  where status = 'pending'
    and coalesce(payment_status, 'pending') = 'pending'
    and lower(coalesce(payment_method, '')) not in ('cash', 'espèces', 'especes', 'cash_on_site')
    and created_at < now() - p_older_than;
  get diagnostics v_count = row_count;
  return v_count;
end;
$$;

revoke all on function public.book_ticket_v2(uuid, uuid, integer, date, uuid, text, text, text, text, text, uuid, boolean) from public, anon, authenticated;
revoke all on function public.api_settle_booking_payment(uuid, uuid, text, integer, boolean) from public, anon, authenticated;
revoke all on function public.api_settle_participant_payment(uuid, uuid, text, integer) from public, anon, authenticated;
revoke all on function public.api_expire_pending_bookings(interval) from public, anon, authenticated;
grant execute on function public.book_ticket_v2(uuid, uuid, integer, date, uuid, text, text, text, text, text, uuid, boolean) to service_role;
grant execute on function public.api_settle_booking_payment(uuid, uuid, text, integer, boolean) to service_role;
grant execute on function public.api_settle_participant_payment(uuid, uuid, text, integer) to service_role;
grant execute on function public.api_expire_pending_bookings(interval) to service_role;
