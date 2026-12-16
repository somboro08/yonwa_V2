import { createClient } from "https://esm.sh/@supabase/supabase-js@2.49.1";

const corsHeaders = {
  "Access-Control-Allow-Origin": "*",
  "Access-Control-Allow-Headers": "authorization, x-client-info, apikey, content-type",
  "Access-Control-Allow-Methods": "POST, OPTIONS",
};

const json = (body: Record<string, unknown>, status = 200) =>
  new Response(JSON.stringify(body), {
    status,
    headers: { ...corsHeaders, "Content-Type": "application/json" },
  });

Deno.serve(async (req: Request) => {
  if (req.method === "OPTIONS") return new Response("ok", { headers: corsHeaders });
  if (req.method !== "POST") return json({ error: "Méthode non autorisée" }, 405);

  try {
    const url = Deno.env.get("SUPABASE_URL");
    const anonKey = Deno.env.get("SUPABASE_ANON_KEY");
    const serviceRoleKey = Deno.env.get("SUPABASE_SERVICE_ROLE_KEY");
    if (!url || !anonKey || !serviceRoleKey) {
      throw new Error("Configuration Supabase incomplète");
    }

    const authorization = req.headers.get("Authorization");
    if (!authorization) return json({ error: "Authentification requise" }, 401);

    const authClient = createClient(url, anonKey, {
      global: { headers: { Authorization: authorization } },
      auth: { persistSession: false, autoRefreshToken: false },
    });
    const { data: { user }, error: authError } = await authClient.auth.getUser();
    if (authError || !user) return json({ error: "Session invalide ou expirée" }, 401);

    const db = createClient(url, serviceRoleKey, {
      auth: { persistSession: false, autoRefreshToken: false },
    });

    const body = await req.json().catch(() => ({}));
    const qrToken = typeof body.qr_token === "string" ? body.qr_token.trim() : "";
    const ticketCode = typeof body.ticket_code === "string"
      ? body.ticket_code.trim().toUpperCase()
      : "";
    if ((!qrToken && !ticketCode) || (qrToken && ticketCode)) {
      return json({ error: "Fournis un QR code ou un code de billet valide" }, 400);
    }

    let ticketQuery = db
      .from("tickets")
      .select("id, booking_id, experience_id, ticket_code, status, valid_from, valid_until");
    ticketQuery = qrToken
      ? ticketQuery.eq("qr_token", qrToken)
      : ticketQuery.eq("ticket_code", ticketCode);

    const { data: ticket, error: ticketError } = await ticketQuery.maybeSingle();
    if (ticketError || !ticket) return json({ error: "Ticket introuvable" }, 404);

    const { data: booking, error: bookingError } = await db
      .from("bookings")
      .select("id, experience_id, time_slot_id")
      .eq("id", ticket.booking_id)
      .maybeSingle();
    if (bookingError || !booking || booking.experience_id !== ticket.experience_id) {
      return json({ error: "Réservation associée introuvable ou incohérente" }, 400);
    }

    const { data: profile, error: profileError } = await db
      .from("profiles")
      .select("is_admin")
      .eq("id", user.id)
      .maybeSingle();
    if (profileError) throw profileError;

    let assignedArtisanId: string | null = null;
    if (booking.time_slot_id) {
      const { data: slot, error: slotError } = await db
        .from("time_slots")
        .select("artisan_id, experience_id")
        .eq("id", booking.time_slot_id)
        .maybeSingle();
      if (slotError) throw slotError;
      if (!slot || (slot.experience_id && slot.experience_id !== ticket.experience_id)) {
        return json({ error: "Le créneau associé à ce billet est introuvable ou ne correspond pas à l'expérience" }, 400);
      }
      assignedArtisanId = slot.artisan_id;
    } else {
      const { data: experience, error: experienceError } = await db
        .from("experiences")
        .select("guide_id")
        .eq("id", ticket.experience_id)
        .maybeSingle();
      if (experienceError) throw experienceError;
      assignedArtisanId = experience?.guide_id ?? null;
    }

    if (profile?.is_admin !== true && assignedArtisanId !== user.id) {
      return json({ error: "Seul l'artisan responsable de ce créneau peut valider ce ticket" }, 403);
    }

    if (ticket.status !== "VALID") {
      const message = ticket.status === "USED"
        ? "Ce ticket a déjà été utilisé"
        : ticket.status === "CANCELLED"
          ? "Ce ticket a été annulé"
          : ticket.status === "EXPIRED"
            ? "Ce ticket est expiré"
            : "Ce ticket n'est pas valide";
      return json({ error: message, status: ticket.status }, 409);
    }

    const now = new Date();
    if (ticket.valid_from && now < new Date(ticket.valid_from)) {
      return json({ error: "Ce billet n'est pas encore valable" }, 409);
    }
    if (ticket.valid_until && now > new Date(ticket.valid_until)) {
      await db.from("tickets")
        .update({ status: "EXPIRED", updated_at: now.toISOString() })
        .eq("id", ticket.id)
        .eq("status", "VALID");
      return json({ error: "Ce ticket est expiré", status: "EXPIRED" }, 409);
    }

    // Conditional UPDATE is atomic: only one concurrent request can change VALID to USED.
    const { data: usedTicket, error: updateError } = await db
      .from("tickets")
      .update({
        status: "USED",
        used_at: now.toISOString(),
        checked_in_by: user.id,
        updated_at: now.toISOString(),
      })
      .eq("id", ticket.id)
      .eq("status", "VALID")
      .select("id, ticket_code, status, used_at")
      .maybeSingle();

    if (updateError) throw updateError;
    if (!usedTicket) {
      return json({ error: "Ce ticket vient d'être utilisé ou n'est plus valide", status: "USED" }, 409);
    }

    const { error: logError } = await db.from("ticket_access_logs").insert({
      ticket_id: ticket.id,
      action: "VALIDATED",
      acted_by: user.id,
    });
    if (logError) console.error("ticket_access_logs insert failed", logError);

    return json({
      success: true,
      message: "Ticket validé avec succès",
      ticket: usedTicket,
    });
  } catch (error) {
    console.error("validate_ticket error", error);
    return json({
      error: error instanceof Error ? error.message : "Erreur lors de la validation du ticket",
    }, 500);
  }
});
