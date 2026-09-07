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
      Deno.env.get('SUPABASE_SERVICE_ROLE_KEY') ?? ''
    )
    
    const authHeader = req.headers.get('Authorization')
    if (!authHeader) throw new Error('Non autorisé')
    
    const authClient = createClient(
      Deno.env.get('SUPABASE_URL') ?? '',
      Deno.env.get('SUPABASE_ANON_KEY') ?? '',
      { global: { headers: { Authorization: authHeader } } }
    )
    const { data: { user }, error: authError } = await authClient.auth.getUser()
    if (authError || !user) throw new Error('Unauthorized')

    const { card_id } = await req.json()
    if (!card_id) throw new Error('ID de la carte manquant')

    const { data: card, error: cardError } = await supabase
      .from('scratch_cards')
      .select('*')
      .eq('id', card_id)
      .eq('user_id', user.id)
      .single()

    if (cardError || !card) throw new Error('Carte introuvable')
    if (card.status !== 'UNSCRATCHED') throw new Error('Carte déjà révélée ou expirée')

    // Logique basique de récompense aléatoire (pourrait être plus complexe)
    const rand = Math.random()
    let rewardType = 'NONE'
    let rewardValue = 0

    if (rand > 0.8) {
      rewardType = 'PERCENT_DISCOUNT'
      rewardValue = 10 // 10%
    } else if (rand > 0.5) {
      rewardType = 'FIXED_DISCOUNT'
      rewardValue = 1000 // 1000 FCFA
    }

    const { data: updatedCard, error: updateError } = await supabase
      .from('scratch_cards')
      .update({
        status: 'REVEALED',
        reward_type: rewardType,
        reward_value: rewardValue,
        revealed_at: new Date().toISOString()
      })
      .eq('id', card_id)
      .eq('status', 'UNSCRATCHED')
      .select()
      .single()
    
    if (updateError || !updatedCard) throw new Error('Erreur de mise à jour')

    return new Response(
      JSON.stringify({ success: true, reward: updatedCard }),
      { headers: { ...corsHeaders, 'Content-Type': 'application/json' }, status: 200 }
    )
  } catch (error) {
    return new Response(
      JSON.stringify({ error: error.message }),
      { headers: { ...corsHeaders, 'Content-Type': 'application/json' }, status: 400 }
    )
  }
})
