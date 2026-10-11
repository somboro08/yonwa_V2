import { createClient } from 'https://esm.sh/@supabase/supabase-js@2.49.1'

const corsHeaders = {
  'Access-Control-Allow-Origin': '*',
  'Access-Control-Allow-Headers': 'authorization, x-client-info, apikey, content-type',
  'Access-Control-Allow-Methods': 'POST, OPTIONS',
}

function json(body: unknown, status = 200) {
  return new Response(JSON.stringify(body), {
    status,
    headers: { ...corsHeaders, 'Content-Type': 'application/json' },
  })
}

Deno.serve(async (req: Request) => {
  if (req.method === 'OPTIONS') return new Response('ok', { headers: corsHeaders })
  if (req.method !== 'POST') return json({ error: 'Méthode non autorisée' }, 405)

  try {
    const authorization = req.headers.get('Authorization')
    if (!authorization) return json({ error: 'Authentification requise' }, 401)

    const url = Deno.env.get('SUPABASE_URL')
    const anonKey = Deno.env.get('SUPABASE_ANON_KEY')
    const serviceKey = Deno.env.get('SUPABASE_SERVICE_ROLE_KEY')
    if (!url || !anonKey || !serviceKey) throw new Error('Configuration Supabase manquante')

    const authClient = createClient(url, anonKey, {
      global: { headers: { Authorization: authorization } },
      auth: { persistSession: false, autoRefreshToken: false },
    })
    const { data: { user }, error: authError } = await authClient.auth.getUser()
    if (authError || !user) return json({ error: 'Session invalide' }, 401)

    const payload = await req.json()
    const experienceId = payload.experience_id
    const quantity = Number(payload.quantity)
    const bookingDate = new Date(payload.date)
    const fullName = String(payload.full_name ?? user.user_metadata?.display_name ?? '').trim()
    const phone = String(payload.phone ?? '').trim()
    const paymentMethod = String(payload.payment_method ?? 'kkiapay').toLowerCase()
    const timeSlotId = payload.time_slot_id || null
    const couponCode = String(payload.coupon_code ?? '').trim().toUpperCase()

    if (!experienceId || !Number.isInteger(quantity) || quantity < 1 || quantity > 20 ||
      !Number.isFinite(bookingDate.getTime()) || !fullName || !phone ||
      !['kkiapay', 'cash'].includes(paymentMethod)) {
      return json({ error: 'Informations de réservation invalides' }, 400)
    }

    const admin = createClient(url, serviceKey, {
      auth: { persistSession: false, autoRefreshToken: false },
    })
    const { data: experience, error: experienceError } = await admin
      .from('experiences')
      .select('id,title,price_fcfa,images,guide_id,is_active')
      .eq('id', experienceId)
      .eq('is_active', true)
      .maybeSingle()
    if (experienceError || !experience) return json({ error: 'Expérience introuvable ou inactive' }, 404)

    if (timeSlotId) {
      const { data: slot, error: slotError } = await admin
        .from('time_slots')
        .select('id,artisan_id,experience_id,is_active,start_time,recurrence,slot_date,day_of_week,valid_from,valid_until')
        .eq('id', timeSlotId)
        .eq('is_active', true)
        .maybeSingle()
      if (slotError || !slot || slot.artisan_id !== experience.guide_id ||
        (slot.experience_id && slot.experience_id !== experience.id) ||
        String(slot.start_time).slice(0, 8) !== bookingDate.toISOString().slice(11, 19)) {
        return json({ error: 'Créneau indisponible pour cette expérience' }, 409)
      }
      const day = bookingDate.getUTCDay()
      const date = bookingDate.toISOString().slice(0, 10)
      const inRange = (!slot.valid_from || slot.valid_from <= date) && (!slot.valid_until || slot.valid_until >= date)
      const matchesDate = slot.recurrence === 'once'
        ? slot.slot_date === date
        : slot.recurrence === 'daily'
          ? inRange
          : slot.recurrence === 'weekly'
            ? slot.day_of_week === day && inRange
            : false
      if (!matchesDate) return json({ error: 'Créneau indisponible pour cette date' }, 409)
    }

    const baseAmount = Number(experience.price_fcfa) * quantity
    if (!Number.isSafeInteger(baseAmount) || baseAmount <= 0) {
      return json({ error: 'Prix de réservation invalide' }, 409)
    }

    let amount = baseAmount
    let coupon: { id: string; current_uses: number; max_uses: number | null } | null = null
    if (couponCode) {
      const { data, error } = await admin.from('coupons')
        .select('id,discount_type,discount_value,max_uses,current_uses,expires_at')
        .eq('code', couponCode)
        .maybeSingle()
      if (error || !data || (data.expires_at && new Date(data.expires_at) <= new Date()) ||
        data.max_uses == null || Number(data.current_uses ?? 0) >= Number(data.max_uses)) {
        return json({ error: 'Code promo invalide ou expiré' }, 400)
      }
      const discount = Number(data.discount_value)
      if (!Number.isFinite(discount) || discount <= 0) return json({ error: 'Code promo invalide' }, 400)
      if (data.discount_type === 'PERCENT' && discount <= 100) {
        amount = Math.round(baseAmount * (1 - discount / 100))
      } else if (data.discount_type === 'FIXED') {
        amount = Math.max(0, Math.round(baseAmount - discount))
      } else {
        return json({ error: 'Type de code promo non pris en charge' }, 400)
      }
      coupon = { id: data.id, current_uses: Number(data.current_uses ?? 0), max_uses: data.max_uses }
    }
    if (amount <= 0) return json({ error: 'Le montant après réduction doit être supérieur à zéro' }, 400)

    // Cash checkout shows a server-calculated quote first. Do not create an
    // unpaid booking (or consume a coupon) until the user confirms it.
    if (paymentMethod === 'cash' && payload.quote_only === true) {
      return json({ amount, payment_method: paymentMethod })
    }

    const { data: booking, error: bookingError } = await admin.from('bookings').insert({
      experience_id: experience.id,
      experience_title: experience.title,
      experience_image_url: experience.images?.[0] ?? null,
      user_id: user.id,
      full_name: fullName,
      phone,
      participants: quantity,
      date: bookingDate.toISOString(),
      total_fcfa: amount,
      status: 'pending',
      payment_method: paymentMethod,
      payment_status: 'pending',
      note: payload.note ? String(payload.note).trim().slice(0, 1000) : null,
      time_slot_id: timeSlotId,
    }).select('id').single()
    if (bookingError || !booking) throw new Error('Impossible de créer la réservation en attente')

    // Claim a coupon use with compare-and-swap so concurrent requests cannot exceed its limit.
    if (coupon) {
      const { data: claimed, error: claimError } = await admin.from('coupons')
        .update({ current_uses: coupon.current_uses + 1 })
        .eq('id', coupon.id)
        .eq('current_uses', coupon.current_uses)
        .lt('current_uses', coupon.max_uses!)
        .select('id')
        .maybeSingle()
      if (claimError || !claimed) {
        await admin.from('bookings').delete().eq('id', booking.id).eq('user_id', user.id)
        return json({ error: 'Ce code promo vient d’être utilisé. Réessaie.' }, 409)
      }
    }

    return json({ booking_id: booking.id, amount })
  } catch (error) {
    console.error('init_payment error', error)
    return json({ error: error instanceof Error ? error.message : 'Erreur lors de la réservation' }, 400)
  }
})
