create extension if not exists pgcrypto;

insert into storage.buckets (id, name, public, file_size_limit, allowed_mime_types)
values (
  'immersive-media',
  'immersive-media',
  true,
  104857600,
  array['image/jpeg', 'image/png', 'image/webp', 'image/avif', 'video/mp4', 'video/webm', 'video/quicktime']
)
on conflict (id) do update
set public = excluded.public,
    file_size_limit = excluded.file_size_limit,
    allowed_mime_types = excluded.allowed_mime_types;

create table if not exists public.immersive_contents (
  id uuid primary key default gen_random_uuid(),
  artisan_id uuid not null references auth.users(id) on delete cascade,
  experience_id uuid references public.experiences(id) on delete set null,
  title text not null,
  description text,
  media_url text not null,
  media_type text not null check (media_type in ('image', 'video')),
  thumbnail_url text,
  duration_seconds integer,
  allow_download boolean not null default false,
  is_active boolean not null default true,
  view_count integer not null default 0,
  reaction_count integer not null default 0,
  comment_count integer not null default 0,
  saved_count integer not null default 0,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

do $$
begin
  if not exists (select 1 from pg_constraint where conname = 'immersive_contents_artisan_id_profiles_fkey') then
    alter table public.immersive_contents
      add constraint immersive_contents_artisan_id_profiles_fkey
      foreign key (artisan_id) references public.profiles(id) on delete cascade;
  end if;
end $$;

create table if not exists public.immersive_content_reactions (
  content_id uuid not null references public.immersive_contents(id) on delete cascade,
  user_id uuid not null references auth.users(id) on delete cascade,
  created_at timestamptz not null default now(),
  primary key (content_id, user_id)
);

create table if not exists public.immersive_content_saves (
  content_id uuid not null references public.immersive_contents(id) on delete cascade,
  user_id uuid not null references auth.users(id) on delete cascade,
  created_at timestamptz not null default now(),
  primary key (content_id, user_id)
);

create table if not exists public.immersive_content_comments (
  id uuid primary key default gen_random_uuid(),
  content_id uuid not null references public.immersive_contents(id) on delete cascade,
  user_id uuid not null references auth.users(id) on delete cascade,
  parent_id uuid references public.immersive_content_comments(id) on delete cascade,
  body text not null,
  like_count integer not null default 0,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

do $$
begin
  if not exists (select 1 from pg_constraint where conname = 'immersive_comments_user_id_profiles_fkey') then
    alter table public.immersive_content_comments
      add constraint immersive_comments_user_id_profiles_fkey
      foreign key (user_id) references public.profiles(id) on delete cascade;
  end if;
end $$;

create table if not exists public.immersive_comment_likes (
  comment_id uuid not null references public.immersive_content_comments(id) on delete cascade,
  user_id uuid not null references auth.users(id) on delete cascade,
  created_at timestamptz not null default now(),
  primary key (comment_id, user_id)
);

create index if not exists idx_immersive_contents_artisan on public.immersive_contents(artisan_id, created_at desc);
create index if not exists idx_immersive_contents_experience on public.immersive_contents(experience_id, created_at desc);
create index if not exists idx_immersive_comments_content on public.immersive_content_comments(content_id, created_at desc);
create index if not exists idx_immersive_comments_parent on public.immersive_content_comments(parent_id);

alter table public.immersive_contents enable row level security;
alter table public.immersive_content_reactions enable row level security;
alter table public.immersive_content_saves enable row level security;
alter table public.immersive_content_comments enable row level security;
alter table public.immersive_comment_likes enable row level security;

drop policy if exists "Public can view active immersive contents" on public.immersive_contents;
drop policy if exists "Artisans manage own immersive contents" on public.immersive_contents;
create policy "Public can view active immersive contents"
  on public.immersive_contents for select
  using (is_active = true);
create policy "Artisans manage own immersive contents"
  on public.immersive_contents for all
  to authenticated
  using (auth.uid() = artisan_id)
  with check (auth.uid() = artisan_id);

drop policy if exists "Authenticated can view immersive reactions" on public.immersive_content_reactions;
drop policy if exists "Users manage own immersive reactions" on public.immersive_content_reactions;
create policy "Authenticated can view immersive reactions"
  on public.immersive_content_reactions for select
  using (true);
create policy "Users manage own immersive reactions"
  on public.immersive_content_reactions for all
  to authenticated
  using (auth.uid() = user_id)
  with check (auth.uid() = user_id);

drop policy if exists "Authenticated can view immersive saves" on public.immersive_content_saves;
drop policy if exists "Users manage own immersive saves" on public.immersive_content_saves;
create policy "Authenticated can view immersive saves"
  on public.immersive_content_saves for select
  to authenticated
  using (auth.uid() = user_id);
create policy "Users manage own immersive saves"
  on public.immersive_content_saves for all
  to authenticated
  using (auth.uid() = user_id)
  with check (auth.uid() = user_id);

drop policy if exists "Public can view immersive comments" on public.immersive_content_comments;
drop policy if exists "Users create immersive comments" on public.immersive_content_comments;
drop policy if exists "Users manage own immersive comments" on public.immersive_content_comments;
create policy "Public can view immersive comments"
  on public.immersive_content_comments for select
  using (true);
create policy "Users create immersive comments"
  on public.immersive_content_comments for insert
  to authenticated
  with check (auth.uid() = user_id);
create policy "Users manage own immersive comments"
  on public.immersive_content_comments for update
  to authenticated
  using (auth.uid() = user_id)
  with check (auth.uid() = user_id);

drop policy if exists "Public can view immersive comment likes" on public.immersive_comment_likes;
drop policy if exists "Users manage own immersive comment likes" on public.immersive_comment_likes;
create policy "Public can view immersive comment likes"
  on public.immersive_comment_likes for select
  using (true);
create policy "Users manage own immersive comment likes"
  on public.immersive_comment_likes for all
  to authenticated
  using (auth.uid() = user_id)
  with check (auth.uid() = user_id);

drop policy if exists "Public can read immersive media" on storage.objects;
drop policy if exists "Users upload own immersive media" on storage.objects;
drop policy if exists "Users update own immersive media" on storage.objects;
drop policy if exists "Users delete own immersive media" on storage.objects;
create policy "Public can read immersive media"
  on storage.objects for select
  using (bucket_id = 'immersive-media');
create policy "Users upload own immersive media"
  on storage.objects for insert
  to authenticated
  with check (bucket_id = 'immersive-media' and auth.uid()::text = (storage.foldername(name))[1]);
create policy "Users update own immersive media"
  on storage.objects for update
  to authenticated
  using (bucket_id = 'immersive-media' and auth.uid()::text = (storage.foldername(name))[1])
  with check (bucket_id = 'immersive-media' and auth.uid()::text = (storage.foldername(name))[1]);
create policy "Users delete own immersive media"
  on storage.objects for delete
  to authenticated
  using (bucket_id = 'immersive-media' and auth.uid()::text = (storage.foldername(name))[1]);

create or replace function public.touch_immersive_content_counts()
returns trigger
language plpgsql
security definer
set search_path = public
as $$
begin
  if tg_table_name = 'immersive_content_reactions' then
    update public.immersive_contents
      set reaction_count = (select count(*) from public.immersive_content_reactions where content_id = coalesce(new.content_id, old.content_id))
      where id = coalesce(new.content_id, old.content_id);
  elsif tg_table_name = 'immersive_content_saves' then
    update public.immersive_contents
      set saved_count = (select count(*) from public.immersive_content_saves where content_id = coalesce(new.content_id, old.content_id))
      where id = coalesce(new.content_id, old.content_id);
  elsif tg_table_name = 'immersive_content_comments' then
    update public.immersive_contents
      set comment_count = (select count(*) from public.immersive_content_comments where content_id = coalesce(new.content_id, old.content_id))
      where id = coalesce(new.content_id, old.content_id);
  elsif tg_table_name = 'immersive_comment_likes' then
    update public.immersive_content_comments
      set like_count = (select count(*) from public.immersive_comment_likes where comment_id = coalesce(new.comment_id, old.comment_id))
      where id = coalesce(new.comment_id, old.comment_id);
  end if;
  return coalesce(new, old);
end;
$$;

drop trigger if exists trg_immersive_reaction_counts on public.immersive_content_reactions;
create trigger trg_immersive_reaction_counts after insert or delete on public.immersive_content_reactions
for each row execute function public.touch_immersive_content_counts();

drop trigger if exists trg_immersive_save_counts on public.immersive_content_saves;
create trigger trg_immersive_save_counts after insert or delete on public.immersive_content_saves
for each row execute function public.touch_immersive_content_counts();

drop trigger if exists trg_immersive_comment_counts on public.immersive_content_comments;
create trigger trg_immersive_comment_counts after insert or delete on public.immersive_content_comments
for each row execute function public.touch_immersive_content_counts();

drop trigger if exists trg_immersive_comment_like_counts on public.immersive_comment_likes;
create trigger trg_immersive_comment_like_counts after insert or delete on public.immersive_comment_likes
for each row execute function public.touch_immersive_content_counts();

grant select on public.immersive_contents to anon, authenticated;
grant insert, update, delete on public.immersive_contents to authenticated;
grant select on public.immersive_content_reactions to anon, authenticated;
grant insert, delete on public.immersive_content_reactions to authenticated;
grant select on public.immersive_content_saves to authenticated;
grant insert, delete on public.immersive_content_saves to authenticated;
grant select on public.immersive_content_comments to anon, authenticated;
grant insert, update on public.immersive_content_comments to authenticated;
grant select on public.immersive_comment_likes to anon, authenticated;
grant insert, delete on public.immersive_comment_likes to authenticated;
