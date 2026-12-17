import { createClient } from 'https://esm.sh/@supabase/supabase-js@2.49.1'
import { buildTicketsPdf } from './ticket_pdf.ts'
import { sendTicketEmail } from './email.ts'

const corsHeaders = {
  'Access-Control-Allow-Origin': '*',
  'Access-Control-Allow-Headers': 'authorization, x-client-info, apikey, content-type',
  'Access-Control-Allow-Methods': 'POST, OPTIONS',
}
const json = (body: unknown, status = 200) =>
  new Response(JSON.stringify(body), { status, headers: { ...corsHeaders, 'Content-Type': 'application/json' } })

const uuid = /^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/i

Deno.serve(async (req: Request) => {
  if (req.method === 'OPTIONS') return new Response('ok', { headers: corsHeaders })
  if (req.method !== 'POST') return json({ error: 'Méthode non autorisée' }, 405)

  try {
    const url = Deno.env.get('SUPABASE_URL')
    const anonKey = Deno.env.get('SUPABASE_ANON_KEY')
    const serviceKey = Deno.env.get('SUPABASE_SERVICE_ROLE_KEY')
    if (!url || !anonKey || !serviceKey) throw new Error('Configuration Supabase manquante')

    const authorization = req.headers.get('Authorization')
    if (!authorization) return json({ error: 'Authentification requise' }, 401)
    const authClient = createClient(url, anonKey, {
      global: { headers: { Authorization: authorization } },
      auth: { persistSession: false, autoRefreshToken: false },
    })
    const { data: { user }, error: authError } = await authClient.auth.getUser()
    if (authError || !user) return json({ error: 'Session invalide. Reconnecte-toi.' }, 401)

    const body = await req.json()
    const existingBooking = body.booking_id ? String(body.booking_id) : null
    const quoteOnly = body.quote_only === true
    const method = existingBooking ? 'mobile_money' : String(body.payment_method ?? '')

    // Tant que Kkiapay n'est pas actif, le paiement en ligne n'est accepté que si
    // la simulation a été explicitement activée dans les secrets Supabase.
    if (method === 'mobile_money' && !quoteOnly && Deno.env.get('PAYMENT_MODE') !== 'simulated') {
      return json({ error: 'Le paiement Mobile Money n’est pas encore activé.' }, 503)
    }

    const email = String(body.email || user.email || '').trim()
    if (!quoteOnly && !/^[^\s@<>,;]+@[^\s@<>,;]+\.[^\s@<>,;]+$/.test(email)) {
      return json({ error: 'Adresse e-mail invalide' }, 400)
    }

    const admin = createClient(url, serviceKey, { auth: { persistSession: false, autoRefreshToken: false } })
    let result
    if (existingBooking) {
      if (!uuid.test(existingBooking)) return json({ error: 'Réservation invalide' }, 400)
      result = await admin.rpc('pay_pending_booking', { p_user_id: user.id, p_booking_id: existingBooking })
    } else {
      const experienceId = String(body.experience_id ?? '')
      const slotId = body.time_slot_id ? String(body.time_slot_id) : null
      const requestId = body.request_id ? String(body.request_id) : null
      if (!uuid.test(experienceId) || (slotId && !uuid.test(slotId)) || (requestId && !uuid.test(requestId)) ||
        !(quoteOnly || /^\d{4}-\d{2}-\d{2}$/.test(String(body.date ?? '')))) {
        return json({ error: 'Informations de réservation invalides' }, 400)
      }
      result = await admin.rpc('book_ticket', {
        p_user_id: user.id,
        p_experience_id: experienceId,
        p_quantity: Number(body.quantity),
        p_date: body.date || null,
        p_time_slot_id: slotId,
        p_full_name: String(body.full_name ?? '').slice(0, 120),
        p_phone: String(body.phone ?? '').slice(0, 30),
        p_payment_method: method,
        p_coupon_code: body.coupon_code ? String(body.coupon_code).slice(0, 40) : null,
        p_request_id: requestId,
        p_quote_only: quoteOnly,
      })
    }
    if (result.error) {
      // P0001 = message métier levé par nos fonctions SQL.
      if (result.error.code === 'P0001') return json({ error: result.error.message }, 409)
      console.error('checkout_ticket rpc', result.error)
      return json({ error: 'La réservation n’a pas pu être enregistrée.' }, 500)
    }
    if (quoteOnly) return json({ amount: result.data.amount })

    const bookingId = result.data.booking_id as string
    const [{ data: booking, error: bookingError }, { data: tickets, error: ticketsError }] = await Promise.all([
      admin.from('bookings').select('*, experiences(title, city)').eq('id', bookingId).single(),
      admin.from('tickets').select('*').eq('booking_id', bookingId).order('ticket_code'),
    ])
    if (bookingError || !booking || ticketsError) throw new Error('Réservation enregistrée, mais illisible')

    // L'achat est acquis : un échec du PDF ou de l'e-mail ne doit pas l'annuler.
    let emailSent = false
    if (tickets.length > 0) {
      try {
        const title = booking.experiences?.title ?? booking.experience_title ?? 'Expérience Yonwa'
        const date = new Date(booking.date)
        let when = date.toLocaleDateString('fr-FR', {
          timeZone: 'UTC', weekday: 'long', day: 'numeric', month: 'long', year: 'numeric',
        })
        if (booking.time_slot_id) {
          when += ` à ${date.toISOString().slice(11, 16)}`
        }
        const pdf = await buildTicketsPdf({
          title, city: booking.experiences?.city ?? null, when, holder: booking.full_name, tickets,
        })
        emailSent = await sendTicketEmail({
          to: email, holder: booking.full_name, title, when, amount: booking.total_fcfa,
          bookingId, codes: tickets.map((t: { ticket_code: string }) => t.ticket_code), pdf,
        })
      } catch (error) {
        console.error('checkout_ticket email', error)
      }
    }

    return json({ booking_id: bookingId, amount: booking.total_fcfa, tickets, email, email_sent: emailSent })
  } catch (error) {
    console.error('checkout_ticket', error)
    return json({ error: 'Le paiement n’a pas pu aboutir. Vérifie « Réservations » avant de réessayer.' }, 500)
  }
})
