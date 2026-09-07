-- ============================================================
-- Migration: Add admin role + video_immersive bucket
-- ============================================================

-- 1. Ajouter la colonne is_admin à la table profiles
ALTER TABLE profiles ADD COLUMN IF NOT EXISTS is_admin boolean NOT NULL DEFAULT false;

-- 2. Créer le bucket video_immersive (public)
INSERT INTO storage.buckets (id, name, public) 
VALUES ('video_immersive', 'video_immersive', true) 
ON CONFLICT (id) DO NOTHING;

-- 3. Politiques RLS pour video_immersive

-- SELECT : tout le monde peut lire (public)
CREATE POLICY IF NOT EXISTS "video_immersive_select" 
  ON storage.objects FOR SELECT 
  USING (bucket_id = 'video_immersive');

-- INSERT : seuls les admin peuvent uploader
CREATE POLICY IF NOT EXISTS "video_immersive_insert" 
  ON storage.objects FOR INSERT WITH CHECK (
    bucket_id = 'video_immersive' 
    AND auth.role() = 'authenticated'
    AND EXISTS (
      SELECT 1 FROM profiles 
      WHERE profiles.id = auth.uid() 
      AND profiles.is_admin = true
    )
  );

-- DELETE : seuls les admin peuvent supprimer
CREATE POLICY IF NOT EXISTS "video_immersive_delete" 
  ON storage.objects FOR DELETE USING (
    bucket_id = 'video_immersive' 
    AND auth.role() = 'authenticated'
    AND EXISTS (
      SELECT 1 FROM profiles 
      WHERE profiles.id = auth.uid() 
      AND profiles.is_admin = true
    )
  );

-- 4. Pour définir un admin, exécutez :
-- UPDATE profiles SET is_admin = true WHERE id = 'USER_UUID_HERE';
