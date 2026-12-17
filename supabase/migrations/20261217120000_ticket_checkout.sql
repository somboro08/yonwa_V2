-- Achat de tickets en 3 étapes : agenda avec créneaux pris et réservation atomique.
-- Les dates/heures des réservations restent stockées en « heure murale » UTC,
-- comme dans init_payment : 09:00 au Bénin est enregistré 09:00+00.

-- Une occurrence est prise par toute réservation active. Un paiement en ligne
-- abandonné (en attente depuis plus de 15 minutes) ne bloque plus le créneau.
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
        and lower(coalesce(b.payment_method, '')) = 'kkiapay'
        and coalesce(b.payment_status, 'pending') = 'pending'
        and b.created_at < now() - interval '15 minutes'
      )
  );
$$;

revoke all on function public.is_slot_held(uuid, date, uuid) from public, anon, authenticated;

create or replace function public.get_slot_agenda(
  p_artisan_id uuid,
  p_start_date date,
  p_days integer default 7,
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
  day_of_week integer,
  is_booked boolean
)
language sql
stable
security definer
set search_path = ''
as $$
  select
    ts.id, ts.artisan_id, ts.experience_id, ts.title, ts.start_time, ts.end_time,
    d.day::date as slot_date, ts.recurrence, ts.day_of_week,
    public.is_slot_held(ts.id, d.day::date) as is_booked
  from public.time_slots ts
  cross join lateral generate_series(
    p_start_date::timestamp,
    p_start_date::timestamp + make_interval(days => least(greatest(coalesce(p_days, 7), 1), 62) - 1),
    interval '1 day'
  ) as d(day)
  where ts.artisan_id = p_artisan_id
    and ts.is_active
    and (p_experience_id is null or ts.experience_id is null or ts.experience_id = p_experience_id)
    and (
      (ts.recurrence = 'once' and ts.slot_date = d.day::date)
      or (
        ts.recurrence in ('daily', 'weekly')
        and (ts.recurrence = 'daily' or ts.day_of_week = extract(dow from d.day)::integer)
        and (ts.valid_from is null or ts.valid_from <= d.day::date)
        and (ts.valid_until is null or ts.valid_until >= d.day::date)
      )
    )
  order by d.day, ts.start_time;
$$;

revoke all on function public.get_slot_agenda(uuid, date, integer, uuid) from public;
grant execute on function public.get_slot_agenda(uuid, date, integer, uuid) to anon, authenticated;

-- Réservation complète dans une seule transaction. Réservée à l'Edge Function
-- checkout_ticket (service_role) : elle décide si le paiement est accepté.
create or replace function public.book_ticket(
  p_user_id uuid,
  p_experience_id uuid,
  p_quantity integer,
  p_date date,
  p_time_slot_id uuid,
  p_full_name text,
  p_phone text,
  p_payment_method text,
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
  v_cash boolean := p_payment_method = 'cash';
  v_reference text;
  v_code text := nullif(upper(trim(coalesce(p_coupon_code, ''))), '');
begin
  if p_payment_method is null or p_payment_method not in ('mobile_money', 'cash') then
    raise exception 'Mode de paiement invalide';
  end if;
  if p_quantity is null or p_quantity < 1 or p_quantity > 20 then
    raise exception 'Nombre de tickets invalide';
  end if;

  -- Un nouvel envoi de la même demande renvoie la réservation déjà créée.
  if p_request_id is not null and not v_cash and not p_quote_only then
    v_reference := 'SIM-' || p_request_id::text;
    perform pg_advisory_xact_lock(hashtextextended(v_reference, 0));
    select * into v_booking from public.bookings
    where kkiapay_transaction_id = v_reference and user_id = p_user_id;
    if found then
      return jsonb_build_object('booking_id', v_booking.id, 'amount', v_booking.total_fcfa, 'replayed', true);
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

  -- Le paiement sur place est réparti à parts égales entre les participants.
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
    case when v_cash then 'pending' else 'paid' end,
    case when v_cash then 'cash' else 'kkiapay' end,
    -- « simulated » reste exclu du solde retirable des artisans.
    case when v_cash then 'pending' else 'simulated' end,
    p_time_slot_id, v_reference
  ) returning * into v_booking;

  if v_code is not null then
    update public.coupons set current_uses = coalesce(current_uses, 0) + 1 where id = v_coupon.id;
  end if;

  if not v_cash then
    perform public.issue_booking_tickets(v_booking.id);
  end if;

  return jsonb_build_object('booking_id', v_booking.id, 'amount', v_amount, 'replayed', false);
end;
$$;

create or replace function public.issue_booking_tickets(p_booking_id uuid)
returns void
language sql
security definer
set search_path = ''
as $$
  insert into public.tickets (
    booking_id, experience_id, purchaser_user_id, ticket_code, qr_token, status, ticket_type
  )
  select
    b.id, b.experience_id, b.user_id,
    'YON-' || upper(substr(replace(b.id::text, '-', ''), 1, 6)) || '-' || n,
    gen_random_uuid()::text, 'VALID', 'PAID'
  from public.bookings b
  cross join lateral generate_series(1, b.participants) as n
  where b.id = p_booking_id
  on conflict (ticket_code) do nothing;
$$;

-- Règle (en simulation) une réservation restée en attente.
create or replace function public.pay_pending_booking(p_user_id uuid, p_booking_id uuid)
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
  select * into v_booking from public.bookings
  where id = p_booking_id and user_id = p_user_id
  for update;
  if not found then
    raise exception 'Réservation introuvable';
  end if;
  if v_booking.status = 'paid' then
    return jsonb_build_object('booking_id', v_booking.id, 'amount', v_booking.total_fcfa, 'replayed', true);
  end if;
  if lower(v_booking.status) not in ('pending', 'en attente', 'confirmée') then
    raise exception 'Cette réservation ne peut plus être réglée';
  end if;
  if lower(coalesce(v_booking.payment_method, '')) in ('cash', 'espèces', 'especes', 'cash_on_site') then
    raise exception 'Cette réservation se règle en espèces sur place';
  end if;
  v_date := (v_booking.date at time zone 'UTC')::date;
  if v_date < v_local_now::date then
    raise exception 'La date de cette réservation est passée';
  end if;
  if v_booking.time_slot_id is not null then
    perform pg_advisory_xact_lock(hashtextextended(v_booking.time_slot_id::text || v_date::text, 0));
    if public.is_slot_held(v_booking.time_slot_id, v_date, v_booking.id) then
      raise exception 'Ce créneau a été pris entre-temps';
    end if;
  end if;

  update public.bookings
  set status = 'paid', payment_status = 'simulated'
  where id = v_booking.id;
  perform public.issue_booking_tickets(v_booking.id);

  return jsonb_build_object('booking_id', v_booking.id, 'amount', v_booking.total_fcfa, 'replayed', false);
end;
$$;

revoke all on function public.book_ticket(uuid, uuid, integer, date, uuid, text, text, text, text, uuid, boolean) from public, anon, authenticated;
revoke all on function public.issue_booking_tickets(uuid) from public, anon, authenticated;
revoke all on function public.pay_pending_booking(uuid, uuid) from public, anon, authenticated;
grant execute on function public.book_ticket(uuid, uuid, integer, date, uuid, text, text, text, text, uuid, boolean) to service_role;
grant execute on function public.pay_pending_booking(uuid, uuid) to service_role;
