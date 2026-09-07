-- Migration pour la billetterie et Kkiapay

-- 1. Ajout de `kkiapay_transaction_id` à `bookings`
ALTER TABLE public.bookings ADD COLUMN IF NOT EXISTS kkiapay_transaction_id text;
ALTER TABLE public.bookings ALTER COLUMN status SET DEFAULT 'pending';

-- Contrainte UNIQUE pour garantir l'idempotence des webhooks Kkiapay
ALTER TABLE public.bookings ADD CONSTRAINT unique_kkiapay_transaction UNIQUE (kkiapay_transaction_id);

-- 2. Création de la table `tickets`
CREATE TABLE IF NOT EXISTS public.tickets (
  id uuid primary key default gen_random_uuid(),
  booking_id uuid references public.bookings(id) on delete cascade not null,
  experience_id uuid references public.experiences(id) on delete cascade not null,
  purchaser_user_id uuid references auth.users(id) not null,
  ticket_code text not null unique,
  qr_token text not null unique,
  status text not null default 'VALID', -- VALID, USED, EXPIRED, CANCELLED
  ticket_type text not null default 'PAID', -- PAID, FREE_REWARD, PROMOTIONAL
  valid_from timestamptz,
  valid_until timestamptz,
  used_at timestamptz,
  checked_in_by uuid references auth.users(id),
  created_at timestamptz default now(),
  updated_at timestamptz default now()
);

-- Index pour la table tickets
CREATE INDEX IF NOT EXISTS idx_tickets_booking ON public.tickets(booking_id);
CREATE INDEX IF NOT EXISTS idx_tickets_purchaser ON public.tickets(purchaser_user_id);
CREATE INDEX IF NOT EXISTS idx_tickets_qr_token ON public.tickets(qr_token);
CREATE INDEX IF NOT EXISTS idx_tickets_ticket_code ON public.tickets(ticket_code);

-- RLS tickets
ALTER TABLE public.tickets ENABLE ROW LEVEL SECURITY;
CREATE POLICY "Les utilisateurs voient leurs propres tickets" ON public.tickets FOR SELECT USING (auth.uid() = purchaser_user_id);
-- Les artisans voient les tickets liés à leurs expériences
CREATE POLICY "Les artisans voient les tickets de leurs expériences" ON public.tickets FOR SELECT USING (
  EXISTS (SELECT 1 FROM public.experiences WHERE experiences.id = tickets.experience_id AND experiences.guide_id = auth.uid())
);

-- 3. Création de la table `ticket_access_logs`
CREATE TABLE IF NOT EXISTS public.ticket_access_logs (
  id uuid primary key default gen_random_uuid(),
  ticket_id uuid references public.tickets(id) on delete cascade not null,
  action text not null, -- SCAN_ATTEMPT, VALIDATED, REJECTED, SHARED
  acted_by uuid references auth.users(id),
  created_at timestamptz default now()
);

-- 4. Création des tables Gamification (Coupons & Cartes à gratter)
CREATE TABLE IF NOT EXISTS public.coupons (
  id uuid primary key default gen_random_uuid(),
  code text not null unique,
  discount_type text not null, -- PERCENT, FIXED
  discount_value numeric not null,
  max_uses integer default 1,
  current_uses integer default 0,
  expires_at timestamptz,
  created_at timestamptz default now()
);

CREATE TABLE IF NOT EXISTS public.scratch_cards (
  id uuid primary key default gen_random_uuid(),
  user_id uuid references auth.users(id) on delete cascade not null,
  status text not null default 'UNSCRATCHED', -- UNSCRATCHED, REVEALED, USED, EXPIRED
  reward_type text, -- PERCENT_DISCOUNT, FIXED_DISCOUNT, FREE_TICKET, NONE
  reward_value numeric,
  experience_id uuid references public.experiences(id),
  expires_at timestamptz,
  revealed_at timestamptz,
  used_at timestamptz,
  created_at timestamptz default now()
);

ALTER TABLE public.scratch_cards ENABLE ROW LEVEL SECURITY;
CREATE POLICY "Les utilisateurs voient leurs cartes" ON public.scratch_cards FOR SELECT USING (auth.uid() = user_id);

-- 5. MIGRATION HARD: Convertir les anciens bookings en tickets
-- REGLE: Ne migre que si kkiapay_transaction_id est NOT NULL (vraie transaction) 
-- Les vieux paiements "mockés" en cash ou mobile money local ne deviendront PAS des tickets VALID automatiquement
DO $$
DECLARE
  b record;
  i integer;
  new_status text;
  generated_code text;
  generated_qr text;
BEGIN
  -- Seuls les paiements avec une trace Kkiapay (transaction_id non nul) ou explicitement marqués "paid"
  FOR b IN SELECT * FROM public.bookings WHERE status = 'paid' AND kkiapay_transaction_id IS NOT NULL LOOP
    
    IF b.date >= now() THEN
      new_status := 'VALID';
    ELSE
      new_status := 'USED';
    END IF;

    FOR i IN 1..b.participants LOOP
      -- Code simple: YON-{booking_id court}-{i}
      generated_code := 'YON-' || upper(substr(b.id::text, 1, 6)) || '-' || i;
      generated_qr := encode(gen_random_bytes(16), 'hex');

      INSERT INTO public.tickets (
        booking_id, experience_id, purchaser_user_id, ticket_code, qr_token, status, ticket_type
      ) VALUES (
        b.id, b.experience_id, b.user_id, generated_code, generated_qr, new_status, 'PAID'
      ) ON CONFLICT DO NOTHING;
    END LOOP;
  END LOOP;
END;
$$;
