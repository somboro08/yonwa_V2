-- Migration 0002 : Séries & Contenus Immersifs
-- NOTE: PGLite local engine — RLS & auth.uid() policies removed (Supabase remote has them)
CREATE TABLE IF NOT EXISTS immersive_contents (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  artisan_id UUID NOT NULL,
  experience_id UUID,
  title TEXT NOT NULL,
  description TEXT,
  media_url TEXT NOT NULL,
  media_type TEXT NOT NULL DEFAULT 'video',
  thumbnail_url TEXT,
  duration_seconds INTEGER,
  allow_download BOOLEAN NOT NULL DEFAULT true,
  view_count INTEGER NOT NULL DEFAULT 0,
  reaction_count INTEGER NOT NULL DEFAULT 0,
  comment_count INTEGER NOT NULL DEFAULT 0,
  saved_count INTEGER NOT NULL DEFAULT 0,
  created_at TIMESTAMPTZ DEFAULT NOW()
);

CREATE TABLE IF NOT EXISTS immersive_comments (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  content_id UUID REFERENCES immersive_contents(id) ON DELETE CASCADE NOT NULL,
  user_id UUID NOT NULL,
  author TEXT NOT NULL,
  body TEXT NOT NULL,
  parent_id UUID REFERENCES immersive_comments(id) ON DELETE CASCADE,
  like_count INTEGER NOT NULL DEFAULT 0,
  created_at TIMESTAMPTZ DEFAULT NOW()
);

CREATE TABLE IF NOT EXISTS immersive_likes (
  content_id UUID REFERENCES immersive_contents(id) ON DELETE CASCADE NOT NULL,
  user_id UUID NOT NULL,
  created_at TIMESTAMPTZ DEFAULT NOW(),
  PRIMARY KEY (content_id, user_id)
);
