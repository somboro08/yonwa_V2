-- Forward-only, additive alignment for the current Yonwa messaging/notification schema.
alter table public.messages
  add column if not exists receiver_id uuid references auth.users(id) on delete set null,
  add column if not exists read boolean not null default false,
  add column if not exists attachment_path text,
  add column if not exists attachment_name text,
  add column if not exists attachment_mime_type text,
  add column if not exists read_at timestamptz;

update public.messages m
set receiver_id = case
  when m.sender_id = c.participant_one then c.participant_two
  when m.sender_id = c.participant_two then c.participant_one
  else null
end
from public.conversations c
where m.conversation_id = c.id and m.receiver_id is null;

create index if not exists idx_messages_unread_receiver
  on public.messages(receiver_id, conversation_id, created_at desc) where read = false;

drop policy if exists "Un utilisateur envoie un message" on public.messages;
create policy "Participants envoient un message"
  on public.messages for insert to authenticated
  with check (
    auth.uid() = sender_id
    and exists (
      select 1 from public.conversations c
      where c.id = conversation_id
        and (c.participant_one = auth.uid() or c.participant_two = auth.uid())
        and receiver_id = case when c.participant_one = auth.uid() then c.participant_two else c.participant_one end
    )
  );

drop policy if exists "Participants marquent les messages lus" on public.messages;
create policy "Participants marquent les messages lus"
  on public.messages for update to authenticated
  using (receiver_id = auth.uid() and not read)
  with check (receiver_id = auth.uid() and read);

create or replace function public.guard_message_read_update()
returns trigger language plpgsql set search_path = '' as $$
begin
  if new.id is distinct from old.id
    or new.conversation_id is distinct from old.conversation_id
    or new.sender_id is distinct from old.sender_id
    or new.receiver_id is distinct from old.receiver_id
    or new.content is distinct from old.content
    or new.created_at is distinct from old.created_at
    or new.attachment_path is distinct from old.attachment_path
    or new.attachment_name is distinct from old.attachment_name
    or new.attachment_mime_type is distinct from old.attachment_mime_type
    or old.read
    or not new.read
  then
    raise exception 'Only the recipient can mark a message as read';
  end if;
  new.read_at := now();
  return new;
end;
$$;

drop trigger if exists guard_message_read_update on public.messages;
create trigger guard_message_read_update before update on public.messages
for each row execute function public.guard_message_read_update();

alter table public.notifications
  add column if not exists read boolean not null default false,
  add column if not exists action_url text,
  add column if not exists data jsonb not null default '{}'::jsonb,
  add column if not exists read_at timestamptz;
alter table public.notifications enable row level security;

do $$
declare policy_row record;
begin
  for policy_row in select policyname from pg_policies where schemaname = 'public' and tablename = 'notifications'
  loop
    execute format('drop policy %I on public.notifications', policy_row.policyname);
  end loop;
end $$;

create policy "Users read own notifications"
  on public.notifications for select to authenticated using (user_id = auth.uid());
create policy "Users mark own notifications read"
  on public.notifications for update to authenticated
  using (user_id = auth.uid() and not read)
  with check (user_id = auth.uid() and read);

create or replace function public.guard_notification_read_update()
returns trigger language plpgsql set search_path = '' as $$
begin
  if new.id is distinct from old.id
    or new.user_id is distinct from old.user_id
    or new.type is distinct from old.type
    or new.title is distinct from old.title
    or new.body is distinct from old.body
    or new.data is distinct from old.data
    or new.action_url is distinct from old.action_url
    or new.created_at is distinct from old.created_at
    or old.read
    or not new.read
  then
    raise exception 'Users may only mark their own notification as read';
  end if;
  new.read_at := now();
  return new;
end;
$$;

drop trigger if exists guard_notification_read_update on public.notifications;
create trigger guard_notification_read_update before update on public.notifications
for each row execute function public.guard_notification_read_update();

create index if not exists idx_notifications_unread_user
  on public.notifications(user_id, created_at desc) where read = false;

insert into storage.buckets (id, name, public, file_size_limit, allowed_mime_types)
values ('chat-attachments', 'chat-attachments', false, 10485760,
  array['image/jpeg','image/png','image/webp','image/gif','application/pdf'])
on conflict (id) do update set public = false, file_size_limit = 10485760,
  allowed_mime_types = excluded.allowed_mime_types;

drop policy if exists "Chat participants read attachments" on storage.objects;
create policy "Chat participants read attachments"
  on storage.objects for select to authenticated using (
    bucket_id = 'chat-attachments'
    and exists (
      select 1 from public.conversations c
      where c.id::text = (storage.foldername(name))[1]
        and (c.participant_one = auth.uid() or c.participant_two = auth.uid())
    )
  );
drop policy if exists "Chat participants upload own attachments" on storage.objects;
create policy "Chat participants upload own attachments"
  on storage.objects for insert to authenticated with check (
    bucket_id = 'chat-attachments'
    and lower((storage.foldername(name))[2]) = lower(auth.uid()::text)
    and exists (
      select 1 from public.conversations c
      where c.id::text = (storage.foldername(name))[1]
        and (c.participant_one = auth.uid() or c.participant_two = auth.uid())
    )
  );
drop policy if exists "Users delete own chat attachments" on storage.objects;
create policy "Users delete own chat attachments"
  on storage.objects for delete to authenticated using (
    bucket_id = 'chat-attachments'
    and lower((storage.foldername(name))[2]) = lower(auth.uid()::text)
  );

do $$
begin
  if exists (select 1 from pg_publication where pubname = 'supabase_realtime') then
    if not exists (select 1 from pg_publication_tables where pubname = 'supabase_realtime' and schemaname = 'public' and tablename = 'messages') then
      alter publication supabase_realtime add table public.messages;
    end if;
    if not exists (select 1 from pg_publication_tables where pubname = 'supabase_realtime' and schemaname = 'public' and tablename = 'conversations') then
      alter publication supabase_realtime add table public.conversations;
    end if;
    if not exists (select 1 from pg_publication_tables where pubname = 'supabase_realtime' and schemaname = 'public' and tablename = 'notifications') then
      alter publication supabase_realtime add table public.notifications;
    end if;
  end if;
end $$;
