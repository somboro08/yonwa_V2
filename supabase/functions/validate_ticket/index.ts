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
      Deno.env.get('SUPABASE_SERVICE_ROLE_KEY') ?? '' // Need admin rights to update ticket regardless of RLS, but we verify authorization first
    )

    // Authorization
    const authHeader = req.headers.get('Authorization')
    if (!authHeader) throw new Error('Non autorisé')
    
    // Create an auth client just to verify the user calling the function
    const authClient = createClient(
      Deno.env.get('SUPABASE_URL') ?? '',
      Deno.env.get('SUPABASE_ANON_KEY') ?? '',
      { global: { headers: { Authorization: authHeader } } }
    )
    const { data: { user }, error: authError } = await authClient.auth.getUser()
    if (authError || !user) throw new Error('Unauthorized')

    // Parse input
    const { qr_token, ticket_code } = await req.json()
    if (!qr_token && !ticket_code) throw new Error('Identifiant de ticket manquant')

    // Find ticket
    let query = supabase.from('tickets').select('*, experiences!inner(guide_id)')
    if (qr_token) query = query.eq('qr_token', qr_token)
    else query = query.eq('ticket_code', ticket_code)

    const { data: ticket, error: ticketError } = await query.single()

    if (ticketError || !ticket) throw new Error('Ticket introuvable')

    // Verify ownership/rights (Is the caller the artisan for this experience?)
    // In a real scenario, we might also allow admins.
    if (ticket.experiences.guide_id !== user.id) {
       // Allow admins check if necessary, for now strict check:
       const { data: profile } = await supabase.from('profiles').select('is_admin').eq('id', user.id).single()
       if (!profile || !profile.is_admin) {
           throw new Error('Vous n\'êtes pas autorisé à valider ce ticket')
       }
    }

    // Verify status
    if (ticket.status === 'USED') throw new Error('Ce ticket a déjà été utilisé')
    if (ticket.status === 'CANCELLED') throw new Error('Ce ticket a été annulé')
    if (ticket.status === 'EXPIRED') throw new Error('Ce ticket est expiré')

    const now = new Date()
    if (ticket.valid_from && now < new Date(ticket.valid_from)) {
      throw new Error('Ce billet n’est pas encore valable')
    }
    if (ticket.valid_until && now > new Date(ticket.valid_until)) {
      await supabase.from('tickets')
        .update({ status: 'EXPIRED', updated_at: now.toISOString() })
        .eq('id', ticket.id)
        .eq('status', 'VALID')
      throw new Error('Ce ticket est expiré')
    }

    // Validate atomicity
    const { data: updatedTicket, error: updateError } = await supabase
      .from('tickets')
      .update({ status: 'USED', used_at: new Date().toISOString(), checked_in_by: user.id })
      .eq('id', ticket.id)
      .eq('status', 'VALID') // Optimistic locking
      .select()
      .single()

    if (updateError || !updatedTicket) throw new Error('Erreur de validation simultanée')

    // Log the access
    await supabase.from('ticket_access_logs').insert({
      ticket_id: ticket.id,
      action: 'VALIDATED',
      acted_by: user.id
    })

    return new Response(
      JSON.stringify({ success: true, message: 'Ticket validé avec succès' }),
      { headers: { ...corsHeaders, 'Content-Type': 'application/json' }, status: 200 }
    )

  } catch (error) {
    return new Response(
      JSON.stringify({ error: error.message }),
      { headers: { ...corsHeaders, 'Content-Type': 'application/json' }, status: 400 }
    )
  }
})
