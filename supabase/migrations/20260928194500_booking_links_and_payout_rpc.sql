create or replace function public.create_cash_booking_payment_links()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
declare participant integer;
begin
  if lower(coalesce(new.payment_method, '')) not in ('cash','espèces','especes','cash_on_site') then
    return new;
  end if;
  if new.participants < 1 or mod(new.total_fcfa, new.participants) <> 0 then
    raise exception 'Le montant de réservation ne peut pas être réparti entre les participants';
  end if;
  for participant in 1..new.participants loop
    insert into public.booking_payment_links(booking_id, participant_index, amount_fcfa)
    values (new.id, participant, new.total_fcfa / new.participants)
    on conflict (booking_id, participant_index) do nothing;
  end loop;
  return new;
end;
$$;

drop trigger if exists create_cash_booking_payment_links on public.bookings;
create trigger create_cash_booking_payment_links
after insert on public.bookings
for each row execute function public.create_cash_booking_payment_links();
revoke all on function public.create_cash_booking_payment_links() from public, anon, authenticated;

insert into public.booking_payment_links(booking_id, participant_index, amount_fcfa)
select b.id, n.participant_index, b.total_fcfa / b.participants
from public.bookings b
cross join lateral generate_series(1, b.participants) as n(participant_index)
where lower(coalesce(b.payment_method, '')) in ('cash','espèces','especes','cash_on_site')
  and b.status <> 'paid'
  and b.participants > 0
  and mod(b.total_fcfa, b.participants) = 0
on conflict (booking_id, participant_index) do nothing;

create or replace function public.request_artisan_payout(
  p_amount_fcfa integer,
  p_method text,
  p_destination_name text,
  p_destination_phone text default null,
  p_destination_bank text default null,
  p_destination_account text default null
)
returns public.artisan_payout_requests
language plpgsql
security definer
set search_path = ''
as $$
declare
  artisan uuid := auth.uid();
  available bigint;
  payout public.artisan_payout_requests%rowtype;
begin
  if artisan is null then raise exception 'Connecte-toi pour demander un retrait'; end if;
  perform 1 from public.profiles p where p.id = artisan and p.is_artisan for update;
  if not found then raise exception 'Cette fonctionnalité est réservée aux artisans validés'; end if;
  if p_amount_fcfa is null or p_amount_fcfa <= 0 or length(trim(coalesce(p_destination_name,''))) < 3 then
    raise exception 'Montant ou bénéficiaire invalide';
  end if;
  if p_method = 'mobile_money' and length(trim(coalesce(p_destination_phone,''))) < 8 then
    raise exception 'Renseigne le numéro Mobile Money du bénéficiaire';
  elsif p_method = 'bank_account' and (length(trim(coalesce(p_destination_bank,''))) < 2 or length(trim(coalesce(p_destination_account,''))) < 6) then
    raise exception 'Renseigne la banque et le numéro de compte';
  elsif p_method not in ('mobile_money','bank_account') then
    raise exception 'Mode de retrait invalide';
  end if;

  select
    coalesce((select sum(b.total_fcfa) from public.bookings b join public.experiences e on e.id=b.experience_id
      where e.guide_id=artisan and b.status='paid' and b.payment_status in ('success','completed')),0)
    - coalesce((select sum(r.amount_fcfa) from public.booking_refunds r where r.artisan_id=artisan and r.status='completed'),0)
    - coalesce((select sum(w.amount_fcfa) from public.artisan_payout_requests w where w.artisan_id=artisan and w.status in ('requested','processing','paid')),0)
  into available;
  if p_amount_fcfa > available then raise exception 'Le montant demandé dépasse le solde disponible'; end if;

  insert into public.artisan_payout_requests(
    artisan_id,amount_fcfa,payout_method,destination_name,destination_phone,destination_bank,destination_account
  ) values (
    artisan,p_amount_fcfa,p_method,trim(p_destination_name),nullif(trim(coalesce(p_destination_phone,'')),''),
    nullif(trim(coalesce(p_destination_bank,'')),''),nullif(trim(coalesce(p_destination_account,'')),'')
  ) returning * into payout;
  return payout;
end;
$$;
revoke all on function public.request_artisan_payout(integer,text,text,text,text,text) from public, anon;
grant execute on function public.request_artisan_payout(integer,text,text,text,text,text) to authenticated;
