-- ============================================================
-- Migration: Add admin RLS policies for experiences table
-- Permet aux administrateurs de gérer toutes les expériences
-- ============================================================

-- Les admins peuvent voir toutes les expériences (actives et inactives)
CREATE POLICY IF NOT EXISTS "Les admins peuvent voir toutes les expériences"
  ON experiences FOR SELECT
  USING (
    EXISTS ( 
      SELECT 1 FROM profiles
      WHERE profiles.id = auth.uid()
      AND profiles.is_admin = true
    )
  );

-- Les admins peuvent créer des expériences pour n'importe quel guide
CREATE POLICY IF NOT EXISTS "Les admins peuvent créer toutes les expériences"
  ON experiences FOR INSERT
  WITH CHECK (
    EXISTS (
      SELECT 1 FROM profiles
      WHERE profiles.id = auth.uid()
      AND profiles.is_admin = true
    )
  );

-- Les admins peuvent modifier toutes les expériences
CREATE POLICY IF NOT EXISTS "Les admins peuvent modifier toutes les expériences"
  ON experiences FOR UPDATE
  USING (
    EXISTS (
      SELECT 1 FROM profiles
      WHERE profiles.id = auth.uid()
      AND profiles.is_admin = true
    )
  );

-- Les admins peuvent supprimer toutes les expériences
CREATE POLICY IF NOT EXISTS "Les admins peuvent supprimer toutes les expériences"
  ON experiences FOR DELETE
  USING (
    EXISTS (
      SELECT 1 FROM profiles
      WHERE profiles.id = auth.uid()
      AND profiles.is_admin = true
    )
  );
