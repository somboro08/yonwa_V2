import { serve } from "https://deno.land/std@0.168.0/http/server.ts"
import { createClient } from "https://esm.sh/@supabase/supabase-js@2.7.1"
// Utilisation standard de fetch API pour Kkiapay

const corsHeaders = {
  'Access-Control-Allow-Origin': '*',
  'Access-Control-Allow-Headers': 'authorization, x-client-info, apikey, content-type',
}

serve(async (req) => {
  if (req.method === 'OPTIONS') {
    return new Response('ok', { headers: corsHeaders })
  }

  try {
    // Le client Flutter envoie le transaction_id et le booking_id
    const { transaction_id, booking_id } = await req.json()

    if (!transaction_id || !booking_id) {
      throw new Error('Paramètres manquants')
    }

    // Vérifier auprès de Kkiapay (API REST)
    const kkiapayPrivateKey = Deno.env.get('KKIAPAY_PRIVATE_KEY')
    const kkiapayUrl = `https://api.kkiapay.me/api/v1/transactions/status`
    
    const kkiapayResponse = await fetch(kkiapayUrl, {
      method: 'POST',
      headers: {
        'Accept': 'application/json',
        'Content-Type': 'application/json',
        'x-private-key': kkiapayPrivateKey || '',
      },
      body: JSON.stringify({ transactionId: transaction_id })
    })

    if (!kkiapayResponse.ok) {
      throw new Error('Erreur de validation Kkiapay')
    }

    const kkiapayData = await kkiapayResponse.json()
    
    if (kkiapayData.status !== 'SUCCESS') {
      throw new Error(`Le paiement n'a pas réussi. Statut: ${kkiapayData.status}`)
    }

    // Connexion admin supabase pour générer les tickets et by-pass RLS
    const supabase = createClient(
      Deno.env.get('SUPABASE_URL') ?? '',
      Deno.env.get('SUPABASE_SERVICE_ROLE_KEY') ?? ''
    )

    // Vérifier le booking
    const { data: booking, error: bookingError } = await supabase
      .from('bookings')
      .select('*')
      .eq('id', booking_id)
      .single()

    if (bookingError || !booking) throw new Error('Réservation non trouvée')
    if (booking.status === 'paid') return new Response(JSON.stringify({ message: 'Déjà payé' }), { headers: corsHeaders })

    // Mettre à jour le booking (idempotent grace a l'unique constraint sur kkiapay_transaction_id)
    const { error: updateError } = await supabase
      .from('bookings')
      .update({ status: 'paid', kkiapay_transaction_id: transaction_id })
      .eq('id', booking_id)

    if (updateError) throw new Error('Erreur de mise à jour ou transaction déjà enregistrée')

    // Générer les N tickets
    for (let i = 0; i < booking.participants; i++) {
      const ticketCode = `YON-${booking.id.substring(0,6).toUpperCase()}-${i+1}`
      const qrToken = crypto.randomUUID()
      
      await supabase.from('tickets').insert({
        booking_id: booking.id,
        experience_id: booking.experience_id,
        purchaser_user_id: booking.user_id,
        ticket_code: ticketCode,
        qr_token: qrToken,
        status: 'VALID',
        ticket_type: 'PAID'
      })
    }

    return new Response(
      JSON.stringify({ success: true, message: 'Paiement validé et tickets générés' }),
      { headers: { ...corsHeaders, 'Content-Type': 'application/json' }, status: 200 }
    )
  } catch (error) {
    return new Response(
      JSON.stringify({ error: error.message }),
      { headers: { ...corsHeaders, 'Content-Type': 'application/json' }, status: 400 }
    )
  }
})
