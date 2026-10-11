-- Migration 0001: Schéma initial Yonwa pour PGLite (local dev)
-- NOTE: Adapté pour PGLite — sans auth.users (Better Auth "user" table à la place),
--       sans storage.*, sans RLS auth.uid(). La sécurité réelle est sur Supabase remote.

-- ─────────────────────────────────────────────────────────────
-- PROFILES
-- ─────────────────────────────────────────────────────────────
CREATE TABLE IF NOT EXISTS profiles (
  id TEXT PRIMARY KEY,
  display_name TEXT NOT NULL DEFAULT '',
  email TEXT,
  avatar_url TEXT,
  phone TEXT,
  bio TEXT,
  is_artisan BOOLEAN NOT NULL DEFAULT false,
  is_admin BOOLEAN NOT NULL DEFAULT false,
  created_at TIMESTAMPTZ DEFAULT NOW()
);

-- RPC: upsert profile (open for local dev)
CREATE OR REPLACE FUNCTION public.upsert_profile(
  p_id TEXT,
  p_email TEXT DEFAULT NULL,
  p_display_name TEXT DEFAULT '',
  p_is_artisan BOOLEAN DEFAULT false
)
RETURNS VOID
LANGUAGE plpgsql
AS $$
BEGIN
  INSERT INTO public.profiles (id, email, display_name, is_artisan)
  VALUES (p_id, p_email, p_display_name, p_is_artisan)
  ON CONFLICT (id) DO UPDATE
  SET display_name = COALESCE(p_display_name, profiles.display_name),
      email = COALESCE(p_email, profiles.email),
      is_artisan = COALESCE(p_is_artisan, profiles.is_artisan);
END;
$$;

-- ─────────────────────────────────────────────────────────────
-- EXPÉRIENCES
-- ─────────────────────────────────────────────────────────────
CREATE TABLE IF NOT EXISTS experiences (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  title TEXT NOT NULL,
  tagline TEXT,
  description TEXT,
  city TEXT NOT NULL DEFAULT '',
  category TEXT NOT NULL DEFAULT 'culture',
  guide_name TEXT,
  guide_id TEXT REFERENCES profiles(id),
  images TEXT[] NOT NULL DEFAULT '{}',
  videos TEXT[] NOT NULL DEFAULT '{}',
  rating NUMERIC(2,1) DEFAULT 0,
  review_count INTEGER DEFAULT 0,
  duration TEXT,
  group_size TEXT,
  price_fcfa INTEGER NOT NULL DEFAULT 0,
  latitude DOUBLE PRECISION,
  longitude DOUBLE PRECISION,
  is_active BOOLEAN NOT NULL DEFAULT true,
  allow_download BOOLEAN NOT NULL DEFAULT true,
  created_at TIMESTAMPTZ DEFAULT NOW()
);

CREATE INDEX IF NOT EXISTS idx_experiences_city ON experiences(city);
CREATE INDEX IF NOT EXISTS idx_experiences_category ON experiences(category);
CREATE INDEX IF NOT EXISTS idx_experiences_guide ON experiences(guide_id);
CREATE INDEX IF NOT EXISTS idx_experiences_active ON experiences(is_active);

-- RPC: créer une expérience
CREATE OR REPLACE FUNCTION public.create_experience(
  p_title TEXT,
  p_tagline TEXT DEFAULT NULL,
  p_description TEXT DEFAULT NULL,
  p_city TEXT DEFAULT '',
  p_category TEXT DEFAULT 'culture',
  p_guide_name TEXT DEFAULT NULL,
  p_guide_id TEXT DEFAULT NULL,
  p_images TEXT[] DEFAULT '{}',
  p_videos TEXT[] DEFAULT '{}',
  p_duration TEXT DEFAULT NULL,
  p_group_size TEXT DEFAULT NULL,
  p_price_fcfa INTEGER DEFAULT 0,
  p_latitude DOUBLE PRECISION DEFAULT NULL,
  p_longitude DOUBLE PRECISION DEFAULT NULL,
  p_allow_download BOOLEAN DEFAULT TRUE
)
RETURNS JSONB
LANGUAGE plpgsql
AS $$
DECLARE
  result JSONB;
BEGIN
  INSERT INTO public.experiences (
    title, tagline, description, city, category, guide_name, guide_id,
    images, videos, duration, group_size, price_fcfa, latitude, longitude,
    allow_download, is_active
  ) VALUES (
    TRIM(p_title), p_tagline, p_description, p_city, p_category,
    p_guide_name, p_guide_id, p_images, p_videos, p_duration, p_group_size,
    GREATEST(p_price_fcfa, 0), p_latitude, p_longitude,
    COALESCE(p_allow_download, TRUE), TRUE
  ) RETURNING TO_JSONB(experiences.*) INTO result;
  RETURN result;
END;
$$;

-- ─────────────────────────────────────────────────────────────
-- RÉSERVATIONS
-- ─────────────────────────────────────────────────────────────
CREATE TABLE IF NOT EXISTS bookings (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  experience_id UUID REFERENCES experiences(id),
  experience_title TEXT,
  experience_image_url TEXT,
  user_id TEXT NOT NULL,
  full_name TEXT NOT NULL,
  phone TEXT NOT NULL,
  participants INTEGER NOT NULL DEFAULT 1,
  date TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  total_fcfa INTEGER NOT NULL DEFAULT 0,
  status TEXT NOT NULL DEFAULT 'en attente',
  payment_method TEXT,
  payment_status TEXT DEFAULT 'pending',
  kkiapay_transaction_id TEXT,
  note TEXT,
  created_at TIMESTAMPTZ DEFAULT NOW()
);

CREATE INDEX IF NOT EXISTS idx_bookings_user ON bookings(user_id);
CREATE INDEX IF NOT EXISTS idx_bookings_experience ON bookings(experience_id);

-- RPC: créer une réservation
CREATE OR REPLACE FUNCTION public.create_booking(
  p_experience_id UUID,
  p_experience_title TEXT,
  p_experience_image_url TEXT DEFAULT NULL,
  p_user_id TEXT DEFAULT NULL,
  p_full_name TEXT DEFAULT '',
  p_phone TEXT DEFAULT '',
  p_participants INTEGER DEFAULT 1,
  p_date TIMESTAMPTZ DEFAULT NOW(),
  p_total_fcfa INTEGER DEFAULT 0,
  p_status TEXT DEFAULT 'en attente',
  p_payment_method TEXT DEFAULT NULL,
  p_payment_status TEXT DEFAULT 'pending',
  p_note TEXT DEFAULT NULL
)
RETURNS JSONB
LANGUAGE plpgsql
AS $$
DECLARE
  result JSONB;
BEGIN
  INSERT INTO public.bookings (
    experience_id, experience_title, experience_image_url,
    user_id, full_name, phone, participants,
    date, total_fcfa, status, payment_method, payment_status, note
  ) VALUES (
    p_experience_id, p_experience_title, p_experience_image_url,
    p_user_id, p_full_name, p_phone, p_participants,
    p_date, p_total_fcfa, p_status, p_payment_method, p_payment_status, p_note
  ) RETURNING TO_JSONB(bookings.*) INTO result;
  RETURN result;
END;
$$;

-- ─────────────────────────────────────────────────────────────
-- AVIS (REVIEWS)
-- ─────────────────────────────────────────────────────────────
CREATE TABLE IF NOT EXISTS reviews (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  experience_id UUID REFERENCES experiences(id) ON DELETE CASCADE NOT NULL,
  user_id TEXT NOT NULL,
  rating INTEGER NOT NULL CHECK (rating >= 1 AND rating <= 5),
  comment TEXT,
  created_at TIMESTAMPTZ DEFAULT NOW(),
  UNIQUE(user_id, experience_id)
);

CREATE INDEX IF NOT EXISTS idx_reviews_experience ON reviews(experience_id);

-- Trigger: mettre à jour la note moyenne
CREATE OR REPLACE FUNCTION public.update_experience_rating()
RETURNS TRIGGER AS $$
DECLARE
  avg_rating NUMERIC(2,1);
  total_reviews INTEGER;
BEGIN
  SELECT COALESCE(AVG(rating), 0), COUNT(*) INTO avg_rating, total_reviews
  FROM reviews
  WHERE experience_id = COALESCE(NEW.experience_id, OLD.experience_id);

  UPDATE experiences
  SET rating = avg_rating, review_count = total_reviews
  WHERE id = COALESCE(NEW.experience_id, OLD.experience_id);

  RETURN COALESCE(NEW, OLD);
END;
$$ LANGUAGE plpgsql;

DROP TRIGGER IF EXISTS on_review_change ON reviews;
CREATE TRIGGER on_review_change
  AFTER INSERT OR UPDATE OR DELETE ON reviews
  FOR EACH ROW EXECUTE FUNCTION public.update_experience_rating();

-- ─────────────────────────────────────────────────────────────
-- FAVORIS
-- ─────────────────────────────────────────────────────────────
CREATE TABLE IF NOT EXISTS favorites (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  user_id TEXT NOT NULL,
  experience_id UUID REFERENCES experiences(id) ON DELETE CASCADE NOT NULL,
  created_at TIMESTAMPTZ DEFAULT NOW(),
  UNIQUE(user_id, experience_id)
);

-- ─────────────────────────────────────────────────────────────
-- CONVERSATIONS & MESSAGES
-- ─────────────────────────────────────────────────────────────
CREATE TABLE IF NOT EXISTS conversations (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  booking_id UUID REFERENCES bookings(id),
  experience_id UUID REFERENCES experiences(id),
  experience_title TEXT NOT NULL DEFAULT '',
  participant_one TEXT NOT NULL,
  participant_two TEXT NOT NULL,
  participant_two_name TEXT,
  participant_two_avatar TEXT,
  last_message TEXT,
  last_message_at TIMESTAMPTZ,
  created_at TIMESTAMPTZ DEFAULT NOW()
);

CREATE TABLE IF NOT EXISTS messages (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  conversation_id UUID REFERENCES conversations(id) ON DELETE CASCADE,
  sender_id TEXT NOT NULL,
  content TEXT NOT NULL,
  created_at TIMESTAMPTZ DEFAULT NOW()
);

CREATE INDEX IF NOT EXISTS idx_conversations_participants ON conversations(participant_one, participant_two);
CREATE INDEX IF NOT EXISTS idx_messages_conversation ON messages(conversation_id);

-- ─────────────────────────────────────────────────────────────
-- NOTIFICATIONS
-- ─────────────────────────────────────────────────────────────
CREATE TABLE IF NOT EXISTS notifications (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  user_id TEXT NOT NULL,
  type TEXT NOT NULL DEFAULT 'info',
  title TEXT NOT NULL DEFAULT '',
  body TEXT NOT NULL DEFAULT '',
  data JSONB,
  read BOOLEAN NOT NULL DEFAULT false,
  created_at TIMESTAMPTZ DEFAULT NOW()
);

-- ─────────────────────────────────────────────────────────────
-- CRÉNEAUX HORAIRES (TIME SLOTS)
-- ─────────────────────────────────────────────────────────────
CREATE TABLE IF NOT EXISTS experience_time_slots (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  experience_id UUID REFERENCES experiences(id) ON DELETE CASCADE NOT NULL,
  date DATE NOT NULL,
  start_time TIME NOT NULL,
  end_time TIME NOT NULL,
  max_participants INTEGER NOT NULL DEFAULT 10,
  current_participants INTEGER NOT NULL DEFAULT 0,
  is_available BOOLEAN NOT NULL DEFAULT true,
  created_at TIMESTAMPTZ DEFAULT NOW(),
  UNIQUE(experience_id, date, start_time)
);

-- ─────────────────────────────────────────────────────────────
-- ÉVÉNEMENTS
-- ─────────────────────────────────────────────────────────────
CREATE TABLE IF NOT EXISTS events (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  title TEXT NOT NULL,
  description TEXT,
  date TIMESTAMPTZ NOT NULL,
  location TEXT,
  image_url TEXT,
  organizer_id TEXT,
  category TEXT DEFAULT 'culture',
  price_fcfa INTEGER DEFAULT 0,
  max_attendees INTEGER,
  created_at TIMESTAMPTZ DEFAULT NOW()
);
