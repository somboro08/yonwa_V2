-- ============================================================
-- Migration: Artisan Agenda (Time Slots) System
-- ============================================================

-- 1. Table time_slots — créneaux de disponibilité des artisans
CREATE TABLE IF NOT EXISTS time_slots (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  artisan_id uuid NOT NULL REFERENCES auth.users(id) ON DELETE CASCADE,
  experience_id uuid, -- nullable = applicable à toutes les expériences de l'artisan
  title text, -- ex: "Matin", "Après-midi", "Créneau spécial"
  start_time time NOT NULL,
  end_time time NOT NULL,
  slot_date date, -- pour les créneaux ponctuels (une seule fois)
  recurrence text NOT NULL DEFAULT 'once', -- 'once', 'weekly', 'daily'
  valid_from date, -- pour récurrence : date de début
  valid_until date, -- pour récurrence : date de fin
  day_of_week integer, -- 0=Dimanche..6=Samedi, utilisé pour 'weekly'
  is_active boolean NOT NULL DEFAULT true,
  created_at timestamptz NOT NULL DEFAULT now()
);

-- 2. Index pour performances
CREATE INDEX IF NOT EXISTS idx_time_slots_artisan ON time_slots(artisan_id);
CREATE INDEX IF NOT EXISTS idx_time_slots_date ON time_slots(slot_date);
CREATE INDEX IF NOT EXISTS idx_time_slots_experience ON time_slots(experience_id);

-- 3. Ajouter time_slot_id aux bookings existants
DO $$
BEGIN
  IF NOT EXISTS (
    SELECT 1 FROM information_schema.columns
    WHERE table_name = 'bookings' AND column_name = 'time_slot_id'
  ) THEN
    ALTER TABLE bookings ADD COLUMN time_slot_id uuid REFERENCES time_slots(id) ON DELETE SET NULL;
  END IF;
END $$;

-- 4. RLS Policies pour time_slots
ALTER TABLE time_slots ENABLE ROW LEVEL SECURITY;

-- Tout le monde peut voir les créneaux actifs
CREATE POLICY "Public can view active time slots"
  ON time_slots FOR SELECT
  USING (is_active = true);

-- Les artisans voient tous leurs propres créneaux (actifs ou non)
CREATE POLICY "Artisans can view own time slots"
  ON time_slots FOR SELECT
  USING (auth.uid() = artisan_id);

-- Les artisans peuvent créer leurs propres créneaux
CREATE POLICY "Artisans can create time slots"
  ON time_slots FOR INSERT
  WITH CHECK (auth.uid() = artisan_id);

-- Les artisans peuvent modifier leurs propres créneaux
CREATE POLICY "Artisans can update own time slots"
  ON time_slots FOR UPDATE
  USING (auth.uid() = artisan_id);

-- Les artisans peuvent supprimer leurs propres créneaux
CREATE POLICY "Artisans can delete own time slots"
  ON time_slots FOR DELETE
  USING (auth.uid() = artisan_id);

-- 5. RPC pour récupérer les créneaux disponibles d'un artisan à une date donnée
CREATE OR REPLACE FUNCTION get_available_slots(
  p_artisan_id uuid,
  p_date date,
  p_experience_id uuid DEFAULT NULL
)
RETURNS TABLE (
  id uuid,
  title text,
  start_time time,
  end_time time,
  slot_date date,
  recurrence text,
  day_of_week integer
) AS $$
BEGIN
  RETURN QUERY
  SELECT ts.id, ts.title, ts.start_time, ts.end_time, ts.slot_date, ts.recurrence, ts.day_of_week
  FROM time_slots ts
  WHERE ts.artisan_id = p_artisan_id
    AND ts.is_active = true
    AND (
      -- Créneaux ponctuels pour cette date exacte
      (ts.recurrence = 'once' AND ts.slot_date = p_date)
      OR
      -- Créneaux hebdomadaires : même jour de la semaine, dans la période valide
      (ts.recurrence = 'weekly'
       AND ts.day_of_week = EXTRACT(DOW FROM p_date)::integer
       AND (ts.valid_from IS NULL OR ts.valid_from <= p_date)
       AND (ts.valid_until IS NULL OR ts.valid_until >= p_date))
      OR
      -- Créneaux quotidiens : tous les jours dans la période valide
      (ts.recurrence = 'daily'
       AND (ts.valid_from IS NULL OR ts.valid_from <= p_date)
       AND (ts.valid_until IS NULL OR ts.valid_until >= p_date))
    )
    AND (p_experience_id IS NULL OR ts.experience_id IS NULL OR ts.experience_id = p_experience_id)
  ORDER BY ts.start_time;
END;
$$ LANGUAGE plpgsql SECURITY DEFINER;
