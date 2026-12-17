import { createClient } from "npm:@supabase/supabase-js@2.57.4";

const corsHeaders = {
  "Access-Control-Allow-Origin": "*",
  "Access-Control-Allow-Headers": "authorization, x-client-info, apikey, content-type",
  "Access-Control-Allow-Methods": "POST, OPTIONS",
};

class HttpError extends Error {
  constructor(message: string, readonly status: number) {
    super(message);
  }
}

function json(body: Record<string, unknown>, status = 200) {
  return new Response(JSON.stringify(body), {
    status,
    headers: { ...corsHeaders, "Content-Type": "application/json" },
  });
}

Deno.serve(async (req: Request) => {
  if (req.method === "OPTIONS") return new Response("ok", { headers: corsHeaders });
  if (req.method !== "POST") return json({ error: "Méthode non autorisée." }, 405);

  try {
    const authorization = req.headers.get("Authorization");
    if (!authorization?.startsWith("Bearer ")) {
      throw new HttpError("Connexion requise pour vérifier un ticket.", 401);
    }

    const supabaseUrl = Deno.env.get("SUPABASE_URL");
    const anonKey = Deno.env.get("SUPABASE_ANON_KEY");
    const serviceRoleKey = Deno.env.get("SUPABASE_SERVICE_ROLE_KEY");
    if (!supabaseUrl || !anonKey || !serviceRoleKey) {
      throw new HttpError("Configuration serveur incomplète.", 500);
    }

    const authClient = createClient(supabaseUrl, anonKey, {
      global: { headers: { Authorization: authorization } },
      auth: { persistSession: false, autoRefreshToken: false },
    });
    const { data: authData, error: authError } = await authClient.auth.getUser();
    const user = authData.user;
    if (authError || !user) throw new HttpError("Session invalide. Reconnecte-toi.", 401);

    let body: { qr_token?: unknown; ticket_code?: unknown };
    try {
      body = await req.json();
    } catch {
      throw new HttpError("Requête invalide.", 400);
    }

    const qrToken = typeof body.qr_token === "string" ? body.qr_token.trim() : "";
    const ticketCode = typeof body.ticket_code === "string"
      ? body.ticket_code.trim().toUpperCase()
      : "";
    if ((qrToken.length > 0) === (ticketCode.length > 0)) {
      throw new HttpError("Fournis un QR code ou un code de ticket, pas les deux.", 400);
    }

    const admin = createClient(supabaseUrl, serviceRoleKey, {
      auth: { persistSession: false, autoRefreshToken: false },
    });

    let ticketQuery = admin.from("tickets").select(
      "id, booking_id, experience_id, ticket_code, status, valid_from, valid_until",
    );
    ticketQuery = qrToken
      ? ticketQuery.eq("qr_token", qrToken)
      : ticketQuery.eq("ticket_code", ticketCode);

    const { data: ticket, error: ticketError } = await ticketQuery.maybeSingle();
    if (ticketError) throw new HttpError("Impossible de vérifier ce ticket.", 500);
    if (!ticket) throw new HttpError("Ticket introuvable.", 404);

    // The experience owner and the artisan assigned to the purchased time slot
    // may check the ticket. This is important when a slot is assigned to another
    // artisan than the experience's original guide.
    const [{ data: experience, error: experienceError }, { data: booking, error: bookingError }] =
      await Promise.all([
        admin.from("experiences").select("guide_id").eq("id", ticket.experience_id).maybeSingle(),
        admin.from("bookings").select("time_slot_id, experience_id").eq("id", ticket.booking_id).maybeSingle(),
      ]);

    if (experienceError || bookingError) {
      throw new HttpError("Impossible de vérifier l'organisateur de ce ticket.", 500);
    }
    if (!experience || !booking || booking.experience_id !== ticket.experience_id) {
      throw new HttpError("Les informations de réservation de ce ticket sont incohérentes.", 409);
    }

    let assignedArtisanId: string | null = null;
    if (booking.time_slot_id) {
      const { data: slot, error: slotError } = await admin
        .from("time_slots")
        .select("artisan_id, experience_id")
        .eq("id", booking.time_slot_id)
        .maybeSingle();
      if (slotError) throw new HttpError("Impossible de vérifier le créneau du ticket.", 500);
      if (!slot || (slot.experience_id && slot.experience_id !== ticket.experience_id)) {
        throw new HttpError("Le créneau associé à ce ticket est introuvable ou invalide.", 409);
      }
      assignedArtisanId = slot.artisan_id;
    }

    const { data: profile, error: profileError } = await admin
      .from("profiles")
      .select("is_admin")
      .eq("id", user.id)
      .maybeSingle();
    if (profileError) throw new HttpError("Impossible de vérifier les autorisations.", 500);

    const isExperienceOwner = experience.guide_id === user.id;
    const isAssignedArtisan = assignedArtisanId === user.id;
    const isAdmin = profile?.is_admin === true;
    if (!isExperienceOwner && !isAssignedArtisan && !isAdmin) {
      throw new HttpError("Tu n'es pas autorisé à valider les billets de cette expérience ou de ce créneau.", 403);
    }

    if (ticket.status !== "VALID") {
      const messages: Record<string, string> = {
        USED: "Ce ticket a déjà été utilisé.",
        CANCELLED: "Ce ticket a été annulé.",
        EXPIRED: "Ce ticket a expiré.",
      };
      throw new HttpError(messages[ticket.status] ?? "Ce ticket n'est plus valide.", 409);
    }

    const now = new Date();
    if (ticket.valid_from && now < new Date(ticket.valid_from)) {
      throw new HttpError("Ce billet n'est pas encore valable.", 409);
    }
    if (ticket.valid_until && now > new Date(ticket.valid_until)) {
      await admin.from("tickets")
        .update({ status: "EXPIRED", updated_at: now.toISOString() })
        .eq("id", ticket.id)
        .eq("status", "VALID");
      throw new HttpError("Ce ticket a expiré.", 409);
    }

    // Compare-and-set: only one concurrent scanner can change VALID to USED.
    const { data: consumed, error: consumeError } = await admin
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

    if (consumeError) throw new HttpError("La validation du ticket a échoué. Réessaie.", 500);
    if (!consumed) {
      const { data: latest } = await admin
        .from("tickets")
        .select("status")
        .eq("id", ticket.id)
        .maybeSingle();
      if (latest?.status === "USED") {
        throw new HttpError("Ce ticket vient d'être utilisé. Il n'est plus valable.", 409);
      }
      throw new HttpError("Ce ticket n'est plus disponible.", 409);
    }

    const { error: logError } = await admin.from("ticket_access_logs").insert({
      ticket_id: ticket.id,
      action: "VALIDATED",
      acted_by: user.id,
    });
    if (logError) {
      // The ticket remains consumed even if the optional audit log is unavailable.
      console.error("ticket_access_logs insert failed", logError.message);
    }

    return json({
      success: true,
      message: "Ticket validé avec succès.",
      ticket: consumed,
    });
  } catch (error) {
    if (error instanceof HttpError) return json({ error: error.message }, error.status);
    console.error("validate_ticket failed", error);
    return json({ error: "Une erreur inattendue est survenue pendant la validation." }, 500);
  }
});
