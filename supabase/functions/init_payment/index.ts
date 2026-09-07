import { serve } from "https://deno.land/std@0.168.0/http/server.ts"
import { createClient } from "https://esm.sh/@supabase/supabase-js@2.7.1"

const corsHeaders = {
  'Access-Control-Allow-Origin': '*',
  'Access-Control-Allow-Headers': 'authorization, x-client-info, apikey, content-type',
}

serve(async (req) => {
  if (req.method === 'OPTIONS') {
    return new Response('ok', { headers: corsHeaders })
  }

  try {
    const supabase = createClient(
      Deno.env.get('SUPABASE_URL') ?? '',
      Deno.env.get('SUPABASE_ANON_KEY') ?? '',
      { global: { headers: { Authorization: req.headers.get('Authorization')! } } }
    )

    // Get user id from token
    const { data: { user }, error: authError } = await supabase.auth.getUser()
    if (authError || !user) throw new Error('Unauthorized')

    const { experience_id, quantity, date, coupon_code, participants, phone, full_name, time_slot_id, note } = await req.json()

    if (!experience_id || !quantity) {
      throw new Error('Paramètres manquants')
    }

    // Récupérer le prix de l'expérience depuis la DB
    const { data: experience, error: expError } = await supabase
      .from('experiences')
      .select('price_fcfa')
      .eq('id', experience_id)
      .single()

    if (expError || !experience) throw new Error('Expérience non trouvée')

    let total_fcfa = experience.price_fcfa * quantity

    // Appliquer le coupon si présent
    if (coupon_code) {
      const { data: coupon } = await supabase
        .from('coupons')
        .select('*')
        .eq('code', coupon_code)
        .single()

      if (coupon && (coupon.expires_at == null || new Date(coupon.expires_at) > new Date()) && coupon.current_uses < coupon.max_uses) {
        if (coupon.discount_type === 'PERCENT') {
          total_fcfa = total_fcfa - (total_fcfa * (coupon.discount_value / 100))
        } else if (coupon.discount_type === 'FIXED') {
          total_fcfa = Math.max(0, total_fcfa - coupon.discount_value)
        }
      }
    }

    // Créer la réservation avec statut PENDING
    const { data: booking, error: bookingError } = await supabase
      .from('bookings')
      .insert({
        experience_id,
        user_id: user.id,
        full_name: full_name || user.user_metadata?.display_name || 'Client',
        phone: phone || '',
        participants: quantity,
        date: date,
        total_fcfa: Math.round(total_fcfa),
        status: 'pending',
        note: note,
        // time_slot_id could be added if schema supports it, omitted here for brevity
      })
      .select()
      .single()

    if (bookingError) throw bookingError

    return new Response(
      JSON.stringify({ booking_id: booking.id, amount: Math.round(total_fcfa) }),
      { headers: { ...corsHeaders, 'Content-Type': 'application/json' }, status: 200 }
    )
  } catch (error) {
    return new Response(
      JSON.stringify({ error: error.message }),
      { headers: { ...corsHeaders, 'Content-Type': 'application/json' }, status: 400 }
    )
  }
})
