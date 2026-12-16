-- Ticket sharing inside Yonwa conversations.
-- The QR token is intentionally visible only to the two participants of the message.
alter table public.messages
  add column if not exists attachment_metadata jsonb not null default '{}'::jsonb;

do $$
begin
  if not exists (
    select 1 from pg_constraint
    where conname = 'messages_attachment_metadata_object'
      and conrelid = 'public.messages'::regclass
  ) then
    alter table public.messages
      add constraint messages_attachment_metadata_object
      check (jsonb_typeof(attachment_metadata) = 'object');
  end if;
end $$;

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
    or new.attachment_metadata is distinct from old.attachment_metadata
    or old.read
    or not new.read
  then
    raise exception 'Only the recipient can mark a message as read';
  end if;
  new.read_at := now();
  return new;
end;
$$;
