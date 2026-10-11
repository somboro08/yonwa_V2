-- Yonwa API data contract. PostgreSQL 14+; no Supabase extension/auth schema/RLS required.

create table if not exists profiles (
  id uuid primary key,
  display_name text not null default '', email text, avatar_url text, phone text, bio text,
  is_artisan boolean not null default false, is_admin boolean not null default false,
  created_at timestamptz not null default now(), updated_at timestamptz not null default now()
);
create table if not exists experiences (
  id uuid primary key default gen_random_uuid(), title text not null, tagline text, description text,
  city text not null, category text not null, guide_name text, guide_id uuid not null references profiles(id),
  images text[] not null default '{}', videos text[] not null default '{}', rating numeric(2,1) not null default 0,
  review_count integer not null default 0, duration text, group_size text, price_fcfa integer not null default 0,
  latitude double precision, longitude double precision, is_active boolean not null default true,
  allow_download boolean not null default true, created_at timestamptz not null default now(), updated_at timestamptz not null default now()
);
create table if not exists time_slots (
  id uuid primary key default gen_random_uuid(), artisan_id uuid not null references profiles(id), experience_id uuid references experiences(id) on delete cascade,
  title text, start_time time not null, end_time time not null, slot_date date, recurrence text not null check(recurrence in ('once','daily','weekly')),
  valid_from date, valid_until date, day_of_week smallint, is_active boolean not null default true, created_at timestamptz not null default now()
);
create table if not exists bookings (
  id uuid primary key default gen_random_uuid(), experience_id uuid references experiences(id), experience_title text, experience_image_url text,
  user_id uuid not null references profiles(id), full_name text not null, phone text not null, participants integer not null default 1,
  date timestamptz not null, total_fcfa integer not null, status text not null default 'pending', payment_method text,
  payment_status text default 'pending', note text, time_slot_id uuid references time_slots(id) on delete set null,
  kkiapay_transaction_id text, created_at timestamptz not null default now()
);
create table if not exists booking_payment_links (
  id uuid primary key default gen_random_uuid(), booking_id uuid not null references bookings(id) on delete cascade,
  participant_index integer not null, amount_fcfa integer not null, token uuid not null unique default gen_random_uuid(),
  status text not null default 'pending', payer_user_id uuid references profiles(id), kkiapay_transaction_id text, paid_at timestamptz,
  unique(booking_id,participant_index)
);
create table if not exists payment_transactions (
  id uuid primary key default gen_random_uuid(), provider text not null, provider_transaction_id text not null,
  booking_id uuid not null references bookings(id), participant_index integer, amount_fcfa integer not null,
  status text not null, created_at timestamptz not null default now(), unique(provider,provider_transaction_id)
);
create table if not exists tickets (
  id uuid primary key default gen_random_uuid(), booking_id uuid not null references bookings(id) on delete cascade,
  experience_id uuid references experiences(id), purchaser_user_id uuid not null references profiles(id), ticket_code text not null unique,
  qr_token uuid not null unique default gen_random_uuid(), status text not null default 'VALID', ticket_type text not null default 'PAID',
  used_at timestamptz, checked_in_by uuid references profiles(id), created_at timestamptz not null default now()
);
create table if not exists ticket_access_logs(id uuid primary key default gen_random_uuid(),ticket_id uuid not null references tickets(id),action text not null,acted_by uuid references profiles(id),created_at timestamptz not null default now());
create table if not exists coupons(id uuid primary key default gen_random_uuid(),code text not null unique,discount_type text not null,discount_value numeric not null,max_uses integer default 1,current_uses integer not null default 0,expires_at timestamptz,created_at timestamptz not null default now());
create table if not exists reviews(id uuid primary key default gen_random_uuid(),experience_id uuid not null references experiences(id) on delete cascade,user_id uuid not null references profiles(id) on delete cascade,rating integer not null check(rating between 1 and 5),comment text,created_at timestamptz not null default now(),unique(user_id,experience_id));
create table if not exists favorites(id uuid primary key default gen_random_uuid(),user_id uuid not null references profiles(id) on delete cascade,experience_id uuid not null references experiences(id) on delete cascade,created_at timestamptz not null default now(),unique(user_id,experience_id));
create table if not exists conversations(id uuid primary key default gen_random_uuid(),booking_id uuid unique references bookings(id) on delete set null,experience_id uuid references experiences(id),experience_title text not null default '',participant_one uuid not null references profiles(id),participant_two uuid not null references profiles(id),participant_one_name text,participant_one_avatar text,participant_two_name text,participant_two_avatar text,last_message text,last_message_at timestamptz,created_at timestamptz not null default now(),check(participant_one<>participant_two));
create table if not exists messages(id uuid primary key default gen_random_uuid(),conversation_id uuid not null references conversations(id) on delete cascade,sender_id uuid not null references profiles(id),receiver_id uuid references profiles(id),content text not null default '',attachment_path text,attachment_name text,attachment_mime_type text,read boolean not null default false,created_at timestamptz not null default now());
create table if not exists chat_messages(id uuid primary key default gen_random_uuid(),user_id uuid not null references profiles(id) on delete cascade,role text not null,content text not null,experience_id uuid references experiences(id),timestamp timestamptz not null default now());
create table if not exists immersive_contents(id uuid primary key default gen_random_uuid(),artisan_id uuid not null references profiles(id),experience_id uuid references experiences(id),title text not null,description text,media_url text not null,media_type text not null check(media_type in ('image','video')),thumbnail_url text,duration_seconds integer,allow_download boolean not null default false,is_active boolean not null default true,view_count integer not null default 0,reaction_count integer not null default 0,comment_count integer not null default 0,saved_count integer not null default 0,created_at timestamptz not null default now(),updated_at timestamptz not null default now());
create table if not exists immersive_content_comments(id uuid primary key default gen_random_uuid(),content_id uuid not null references immersive_contents(id) on delete cascade,user_id uuid not null references profiles(id),parent_id uuid references immersive_content_comments(id) on delete cascade,body text not null,like_count integer not null default 0,created_at timestamptz not null default now(),updated_at timestamptz not null default now());
create table if not exists immersive_content_reactions(content_id uuid not null references immersive_contents(id) on delete cascade,user_id uuid not null references profiles(id) on delete cascade,created_at timestamptz not null default now(),primary key(content_id,user_id));
create table if not exists immersive_content_saves(content_id uuid not null references immersive_contents(id) on delete cascade,user_id uuid not null references profiles(id) on delete cascade,created_at timestamptz not null default now(),primary key(content_id,user_id));
create table if not exists immersive_comment_likes(comment_id uuid not null references immersive_content_comments(id) on delete cascade,user_id uuid not null references profiles(id) on delete cascade,created_at timestamptz not null default now(),primary key(comment_id,user_id));
create table if not exists events(id uuid primary key default gen_random_uuid(),title text not null,subtitle text,description text,explanation text,city text,poster_url text,event_date timestamptz,is_active boolean not null default true,created_at timestamptz not null default now());
create table if not exists event_media(id uuid primary key default gen_random_uuid(),event_id uuid not null references events(id) on delete cascade,media_url text not null,media_type text not null default 'image',title text,year integer,order_index integer not null default 0,created_at timestamptz not null default now());
create table if not exists event_comments(id uuid primary key default gen_random_uuid(),event_id uuid not null references events(id) on delete cascade,user_id uuid not null references profiles(id),content text not null,created_at timestamptz not null default now());
create table if not exists event_likes(id uuid primary key default gen_random_uuid(),user_id uuid not null references profiles(id) on delete cascade,event_id uuid not null references events(id) on delete cascade,media_id uuid references event_media(id) on delete cascade,created_at timestamptz not null default now(),unique(user_id,event_id,media_id));
create table if not exists event_favorites(id uuid primary key default gen_random_uuid(),user_id uuid not null references profiles(id) on delete cascade,event_id uuid not null references events(id) on delete cascade,created_at timestamptz not null default now(),unique(user_id,event_id));
create table if not exists carousel_slides(id uuid primary key default gen_random_uuid(),title text,subtitle text,image_url text not null,action_url text,sort_order integer not null default 0,is_active boolean not null default true,created_at timestamptz not null default now());
create table if not exists notifications(id uuid primary key default gen_random_uuid(),user_id uuid not null references profiles(id) on delete cascade,type text not null default 'general',title text not null,body text not null default '',data jsonb not null default '{}',action_url text,read boolean not null default false,read_at timestamptz,created_at timestamptz not null default now());
create table if not exists artisan_applications(id uuid primary key default gen_random_uuid(),user_id uuid not null unique references profiles(id) on delete cascade,status text not null default 'draft' check(status in ('draft','pending_review','on_hold','approved','rejected')),current_step smallint not null default 1,activity_name text not null default '',activity_type text not null default '',activity_description text not null default '',activity_years integer,manager_full_name text not null default '',manager_role text not null default '',manager_phone text not null default '',manager_email text not null default '',business_address text not null default '',city text not null default '',district text not null default '',activity_location text not null default '',latitude double precision,longitude double precision,unit_price_fcfa integer,unit_label text not null default 'personne',duration text not null default '',group_size text not null default '',audience text not null default '',availability jsonb not null default '{}',media_paths text[] not null default '{}',identity_document_path text,submitted_at timestamptz,reviewed_at timestamptz,reviewed_by uuid references profiles(id),admin_message text not null default '',created_at timestamptz not null default now(),updated_at timestamptz not null default now());
create table if not exists artisan_application_messages(id uuid primary key default gen_random_uuid(),application_id uuid not null references artisan_applications(id) on delete cascade,sender_id uuid not null references profiles(id),body text not null,created_at timestamptz not null default now());
create table if not exists artisan_payout_requests(id uuid primary key default gen_random_uuid(),artisan_id uuid not null references profiles(id),amount_fcfa integer not null check(amount_fcfa>0),payout_method text not null check(payout_method in ('mobile_money','bank_account')),destination_name text not null,destination_phone text,destination_bank text,destination_account text,status text not null default 'requested',admin_message text not null default '',provider_reference text,created_at timestamptz not null default now(),updated_at timestamptz not null default now(),paid_at timestamptz);
create table if not exists booking_refunds(id uuid primary key default gen_random_uuid(),booking_id uuid not null references bookings(id),artisan_id uuid not null references profiles(id),customer_id uuid not null references profiles(id),amount_fcfa integer not null check(amount_fcfa>0),reason text not null default '',status text not null default 'requested',provider_reference text,admin_message text not null default '',created_at timestamptz not null default now(),updated_at timestamptz not null default now(),completed_at timestamptz);
create table if not exists scratch_cards(id uuid primary key default gen_random_uuid(),user_id uuid not null references profiles(id) on delete cascade,status text not null default 'UNSCRATCHED',reward_type text,reward_value numeric,experience_id uuid references experiences(id),expires_at timestamptz,revealed_at timestamptz,used_at timestamptz,created_at timestamptz not null default now());
create table if not exists file_objects(id uuid primary key default gen_random_uuid(),object_key text not null unique,owner_id uuid not null references profiles(id) on delete cascade,logical_bucket text not null,content_type text not null,expected_size bigint not null,is_private boolean not null,status text not null check(status in ('pending','ready','deleted')),created_at timestamptz not null default now(),verified_at timestamptz);
create table if not exists event_follows(user_id uuid not null references profiles(id) on delete cascade,artisan_id uuid not null references profiles(id) on delete cascade,created_at timestamptz not null default now(),primary key(user_id,artisan_id));

create index if not exists experiences_active_created_idx on experiences(is_active,created_at desc);
create index if not exists bookings_user_created_idx on bookings(user_id,created_at desc);
create index if not exists messages_conversation_created_idx on messages(conversation_id,created_at desc);
create index if not exists immersive_active_created_idx on immersive_contents(is_active,created_at desc);
create index if not exists notifications_user_created_idx on notifications(user_id,created_at desc);
