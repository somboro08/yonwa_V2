-- Conversations can only be opened by the booking customer with the experience's artisan.
drop policy if exists "Un utilisateur insère une conversation" on public.conversations;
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

create or replace function public.guard_conversation_update()
returns trigger language plpgsql set search_path = '' as $$
begin
  if new.id is distinct from old.id
    or new.booking_id is distinct from old.booking_id
    or new.experience_id is distinct from old.experience_id
    or new.experience_title is distinct from old.experience_title
    or new.participant_one is distinct from old.participant_one
    or new.participant_two is distinct from old.participant_two
    or new.participant_two_name is distinct from old.participant_two_name
    or new.participant_two_avatar is distinct from old.participant_two_avatar
    or new.created_at is distinct from old.created_at
  then
    raise exception 'Conversation participants and booking details are immutable';
  end if;
  return new;
end;
$$;

drop trigger if exists guard_conversation_update on public.conversations;
create trigger guard_conversation_update before update on public.conversations
for each row execute function public.guard_conversation_update();
