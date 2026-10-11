import { createClient } from 'https://esm.sh/@supabase/supabase-js@2.49.1'

const corsHeaders = {
  'Access-Control-Allow-Origin': '*',
  'Access-Control-Allow-Headers': 'authorization, x-client-info, apikey, content-type',
  'Access-Control-Allow-Methods': 'POST, OPTIONS',
}
const json = (body: unknown, status = 200) => new Response(JSON.stringify(body), { status, headers: { ...corsHeaders, 'Content-Type': 'application/json' } })

Deno.serve(async (req: Request) => {
  if (req.method === 'OPTIONS') return new Response('ok', { headers: corsHeaders })
  if (req.method !== 'POST') return json({ error: 'Méthode non autorisée' }, 405)
  try {
    const { SUPABASE_URL: url, SUPABASE_SERVICE_ROLE_KEY: serviceKey } = Deno.env.toObject()
    if (!url || !serviceKey) throw new Error('Configuration Supabase manquante')
    const { payment_link_token: rawToken } = await req.json()
    const token = String(rawToken ?? '')
    if (!/^[0-9a-f-]{36}$/i.test(token)) return json({ error: 'Lien de paiement invalide' }, 404)

    const admin = createClient(url, serviceKey, { auth: { persistSession: false, autoRefreshToken: false } })
    const { data: link, error: linkError } = await admin.from('booking_payment_links')
      .select('id,booking_id,participant_index,amount_fcfa,status')
      .eq('token', token).maybeSingle()
    if (linkError || !link) return json({ error: 'Lien de paiement invalide ou expiré' }, 404)
    if (link.status !== 'pending') return json({ error: 'Cette place est déjà payée ou n’est plus disponible' }, 409)

    const { data: booking, error: bookingError } = await admin.from('bookings')
      .select('id,experience_id,experience_title,experience_image_url,date,participants,status,payment_method')
      .eq('id', link.booking_id).maybeSingle()
    if (bookingError || !booking || booking.status === 'paid' || !['cash','espèces','especes','cash_on_site'].includes(String(booking.payment_method).toLowerCase())) {
      return json({ error: 'Cette réservation n’est plus disponible au paiement' }, 409)
    }
    return json({
      payment_link_token: token,
      booking_id: booking.id,
      experience_id: booking.experience_id,
      experience_title: booking.experience_title,
      experience_image_url: booking.experience_image_url,
      date: booking.date,
      amount: link.amount_fcfa,
      participant_index: link.participant_index,
      status: 'pending',
    })
  } catch (error) {
    console.error('init_participant_payment error', error)
    return json({ error: error instanceof Error ? error.message : 'Erreur de paiement' }, 400)
  }
})
