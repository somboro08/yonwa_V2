-- Remove stale, broad conversation insert rules before installing the scoped policy.
do $$
declare policy_row record;
begin
  for policy_row in select policyname from pg_policies
    where schemaname = 'public' and tablename = 'conversations' and cmd = 'INSERT'
  loop
    execute format('drop policy %I on public.conversations', policy_row.policyname);
  end loop;
end $$;

create policy "Customers open conversations with the assigned artisan"
  on public.conversations for insert to authenticated
  with check (
    participant_one = auth.uid()
    and participant_two <> auth.uid()
    and exists (
      select 1 from public.experiences e
      where e.id = experience_id and e.guide_id = participant_two
    )
    and (
      booking_id is null
      or exists (
        select 1 from public.bookings b
        where b.id = booking_id
          and b.user_id = auth.uid()
          and b.experience_id = conversations.experience_id
      )
    )
  );

drop policy if exists "Un utilisateur met à jour une conversation" on public.conversations;
create policy "Participants update conversation preview"
  on public.conversations for update to authenticated
  using (auth.uid() = participant_one or auth.uid() = participant_two)
  with check (auth.uid() = participant_one or auth.uid() = participant_two);

-- These legacy commerce tables are not used by the current app. RLS with no
-- client policies intentionally keeps their contents private until a real flow exists.
alter table public.coupons enable row level security;
alter table public.ticket_access_logs enable row level security;
alter table public.orders enable row level security;
alter table public.order_items enable row level security;

-- The current clients use the checked booking RPC with p_time_slot_id. Revoke
-- the older overload that trusted a caller-supplied user id without auth.uid().
revoke all on function public.create_booking(
  uuid, text, uuid, text, text, timestamptz, integer, text, integer, text, text, text, text
) from public, anon, authenticated;

-- Prevent direct client invocation of trigger-only security-definer helpers.
revoke all on function public.handle_new_user() from public, anon, authenticated;
revoke all on function public.touch_immersive_content_counts() from public, anon, authenticated;
revoke all on function public.update_experience_rating() from public, anon, authenticated;
