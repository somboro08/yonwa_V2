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
    const { SUPABASE_URL: url, SUPABASE_ANON_KEY: anonKey, SUPABASE_SERVICE_ROLE_KEY: serviceKey, KKIAPAY_PRIVATE_KEY: privateKey } = Deno.env.toObject()
    if (!url || !anonKey || !serviceKey || !privateKey) throw new Error('Configuration de paiement manquante')
    const body = await req.json()
    const transactionId = String(body.transaction_id ?? '')
    const token = String(body.payment_link_token ?? '')
    const bookingId = String(body.booking_id ?? '')
    if (!transactionId || (!token && !bookingId)) throw new Error('Référence de paiement manquante')

    const response = await fetch('https://api.kkiapay.me/api/v1/transactions/status', {
      method: 'POST', headers: { Accept: 'application/json', 'Content-Type': 'application/json', 'x-private-key': privateKey },
      body: JSON.stringify({ transactionId }),
    })
    if (!response.ok) throw new Error('Impossible de confirmer le paiement auprès de Kkiapay')
    const payment = await response.json()
    if (payment.status !== 'SUCCESS') throw new Error('Le paiement n’a pas été confirmé')
    if (payment.transactionId && payment.transactionId !== transactionId) throw new Error('Référence de transaction invalide')

    const db = createClient(url, serviceKey, { auth: { persistSession: false, autoRefreshToken: false } })
    let ownerId: string
    let paidAmount: number
    let booking: Record<string, any>
    let participantIndex: number | null = null
    let linkId: string | null = null
    let authUserId: string | null = null

    if (token) {
      if (!/^[0-9a-f-]{36}$/i.test(token)) throw new Error('Lien de paiement invalide')
      const { data: link, error: linkError } = await db.from('booking_payment_links').select('*').eq('token', token).maybeSingle()
      if (linkError || !link) throw new Error('Lien de paiement invalide')
      if (link.status === 'paid') {
        if (link.kkiapay_transaction_id === transactionId) return json({ success: true, already_paid: true, booking_id: link.booking_id })
        throw new Error('Cette place a déjà été payée')
      }
      if (Number(payment.amount) !== Number(link.amount_fcfa)) throw new Error('Le montant ne correspond pas à cette place')
      const { data: foundBooking, error: bookingError } = await db.from('bookings').select('*').eq('id', link.booking_id).single()
      if (bookingError || !foundBooking) throw new Error('Réservation introuvable')
      booking = foundBooking
      ownerId = booking.user_id
      paidAmount = Number(link.amount_fcfa)
      participantIndex = Number(link.participant_index)
      linkId = link.id
      const authorization = req.headers.get('Authorization')
      if (authorization) {
        const auth = createClient(url, anonKey, { global: { headers: { Authorization: authorization } }, auth: { persistSession: false, autoRefreshToken: false } })
        const { data: { user } } = await auth.auth.getUser()
        authUserId = user?.id ?? null
      }
    } else {
      const authorization = req.headers.get('Authorization')
      if (!authorization) throw new Error('Authentification requise pour cette réservation')
      const auth = createClient(url, anonKey, { global: { headers: { Authorization: authorization } }, auth: { persistSession: false, autoRefreshToken: false } })
      const { data: { user }, error } = await auth.auth.getUser()
      if (error || !user) throw new Error('Session invalide')
      authUserId = user.id
      const { data: foundBooking, error: bookingError } = await db.from('bookings').select('*').eq('id', bookingId).single()
      if (bookingError || !foundBooking || foundBooking.user_id !== user.id) throw new Error('Réservation introuvable ou non autorisée')
      booking = foundBooking
      ownerId = user.id
      paidAmount = Number(booking.total_fcfa)
      if (Number(payment.amount) !== paidAmount) throw new Error('Le montant ne correspond pas à la réservation')
      if (booking.status === 'paid' && booking.kkiapay_transaction_id !== transactionId) throw new Error('Cette réservation est déjà réglée')
    }

    if (participantIndex !== null && authUserId && authUserId === ownerId) {
      // The organizer may pay a cash-on-site participant link on their behalf.
    }
    if (participantIndex !== null) {
      const { data: currentLink } = await db.from('booking_payment_links').select('status,kkiapay_transaction_id').eq('id', linkId).single()
      if (currentLink?.status === 'paid' && currentLink.kkiapay_transaction_id === transactionId) return json({ success: true, already_paid: true, booking_id: booking.id })
      const { data: updatedLink, error: linkUpdateError } = await db.from('booking_payment_links').update({ status: 'paid', payer_user_id: authUserId, kkiapay_transaction_id: transactionId, paid_at: new Date().toISOString() }).eq('id', linkId).eq('status', 'pending').select('id').maybeSingle()
      if (linkUpdateError) throw new Error('Paiement reçu, mais la mise à jour de la place a échoué')
      if (!updatedLink) {
        const { data: latestLink } = await db.from('booking_payment_links').select('status,kkiapay_transaction_id').eq('id', linkId).single()
        if (latestLink?.status !== 'paid' || latestLink.kkiapay_transaction_id !== transactionId) throw new Error('Cette place vient d’être réglée avec une autre transaction')
      }
      const { data: links, error: linksError } = await db.from('booking_payment_links').select('status').eq('booking_id', booking.id)
      if (linksError) throw linksError
      const allPaid = (links ?? []).length >= Number(booking.participants) && (links ?? []).every((item: { status: string }) => item.status === 'paid')
      const { error: bookingUpdateError } = await db.from('bookings').update({ payment_status: allPaid ? 'success' : 'partial', ...(allPaid ? { status: 'paid' } : {}) }).eq('id', booking.id)
      if (bookingUpdateError) throw bookingUpdateError
    } else {
      const { error: bookingUpdateError } = await db.from('bookings').update({ status: 'paid', payment_status: 'success', kkiapay_transaction_id: transactionId }).eq('id', booking.id).eq('user_id', ownerId)
      if (bookingUpdateError) throw bookingUpdateError
      if (['cash','espèces','especes','cash_on_site'].includes(String(booking.payment_method ?? '').toLowerCase())) {
        const { error: linksUpdateError } = await db.from('booking_payment_links').update({ status: 'paid', payer_user_id: ownerId, paid_at: new Date().toISOString() }).eq('booking_id', booking.id).eq('status', 'pending')
        if (linksUpdateError) throw linksUpdateError
      }
    }

    const indices = participantIndex === null ? Array.from({ length: Number(booking.participants) }, (_, index) => index + 1) : [participantIndex]
    const tickets = indices.map((index) => ({
      booking_id: booking.id, experience_id: booking.experience_id, purchaser_user_id: participantIndex === null ? ownerId : (authUserId ?? ownerId),
      ticket_code: `YON-${String(booking.id).replaceAll('-', '').substring(0, 6).toUpperCase()}-${index}`,
      qr_token: crypto.randomUUID(), status: 'VALID', ticket_type: 'PAID',
    }))
    const { error: ticketError } = await db.from('tickets').upsert(tickets, { onConflict: 'ticket_code', ignoreDuplicates: true })
    if (ticketError) throw new Error('Paiement confirmé, la création du billet sera relancée')
    return json({ success: true, booking_id: booking.id, participant_index: participantIndex, amount: paidAmount })
  } catch (error) {
    console.error('verify_payment error', error)
    return json({ error: error instanceof Error ? error.message : 'Erreur de vérification du paiement' }, 400)
  }
})
