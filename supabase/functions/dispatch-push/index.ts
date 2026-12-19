import { createClient } from "https://esm.sh/@supabase/supabase-js@2.49.1";

const corsHeaders = {
  "Access-Control-Allow-Origin": "*",
  "Access-Control-Allow-Headers": "authorization, apikey, x-client-info, content-type",
  "Access-Control-Allow-Methods": "POST, OPTIONS",
};
const json = (body: unknown, status = 200) =>
  new Response(JSON.stringify(body), {
    status,
    headers: { ...corsHeaders, "Content-Type": "application/json" },
  });

function base64Url(value: string | Uint8Array): string {
  const bytes = typeof value === "string" ? new TextEncoder().encode(value) : value;
  let binary = "";
  for (const byte of bytes) binary += String.fromCharCode(byte);
  return btoa(binary).replace(/=/g, "").replace(/\+/g, "-").replace(/\//g, "_");
}

async function getGoogleAccessToken(projectId: string, clientEmail: string, privateKey: string) {
  const now = Math.floor(Date.now() / 1000);
  const header = base64Url(JSON.stringify({ alg: "RS256", typ: "JWT" }));
  const claim = base64Url(JSON.stringify({
    iss: clientEmail,
    scope: "https://www.googleapis.com/auth/firebase.messaging",
    aud: "https://oauth2.googleapis.com/token",
    iat: now,
    exp: now + 3600,
  }));
  const unsigned = header + "." + claim;
  const normalizedKey = privateKey.replace(/\\n/g, "\n");
  const pem = normalizedKey
    .replace("-----BEGIN PRIVATE KEY-----", "")
    .replace("-----END PRIVATE KEY-----", "")
    .replace(/\s/g, "");
  const keyBytes = Uint8Array.from(atob(pem), (c) => c.charCodeAt(0));
  const key = await crypto.subtle.importKey(
    "pkcs8",
    keyBytes,
    { name: "RSASSA-PKCS1-v1_5", hash: "SHA-256" },
    false,
    ["sign"],
  );
  const signature = new Uint8Array(await crypto.subtle.sign(
    "RSASSA-PKCS1-v1_5",
    key,
    new TextEncoder().encode(unsigned),
  ));
  const assertion = unsigned + "." + base64Url(signature);
  const response = await fetch("https://oauth2.googleapis.com/token", {
    method: "POST",
    headers: { "Content-Type": "application/x-www-form-urlencoded" },
    body: new URLSearchParams({
      grant_type: "urn:ietf:params:oauth:grant-type:jwt-bearer",
      assertion,
    }),
  });
  const result = await response.json();
  if (!response.ok || !result.access_token) {
    console.error("Firebase OAuth error", result.error ?? response.status, result.error_description ?? "");
    throw new Error("Authentification Firebase impossible");
  }
  return String(result.access_token);
}

async function sendToUser(
  admin: ReturnType<typeof createClient>,
  projectId: string,
  accessToken: string,
  userId: string,
  title: string,
  body: string,
  data: Record<string, string>,
) {
  const { data: rows, error } = await admin
    .from("push_tokens")
    .select("token")
    .eq("user_id", userId);
  if (error) throw error;
  let sent = 0;
  for (const row of rows ?? []) {
    const response = await fetch(
      `https://fcm.googleapis.com/v1/projects/${projectId}/messages:send`,
      {
        method: "POST",
        headers: {
          Authorization: `Bearer ${accessToken}`,
          "Content-Type": "application/json",
        },
        body: JSON.stringify({
          message: {
            token: row.token,
            notification: { title, body },
            data,
            android: {
              priority: "HIGH",
              notification: {
                channel_id: "yonwa_messages",
                sound: "default",
              },
            },
          },
        }),
      },
    );
    if (response.ok) {
      sent++;
      continue;
    }
    const details = await response.text();
    if (response.status === 404 || details.includes("UNREGISTERED")) {
      await admin.from("push_tokens").delete().eq("token", row.token);
    } else {
      console.error("FCM delivery error", response.status, details.slice(0, 500));
    }
  }
  return sent;
}

Deno.serve(async (req: Request) => {
  if (req.method === "OPTIONS") return new Response("ok", { headers: corsHeaders });
  if (req.method !== "POST") return json({ error: "Méthode non autorisée" }, 405);

  try {
    const url = Deno.env.get("SUPABASE_URL");
    const anonKey = Deno.env.get("SUPABASE_ANON_KEY");
    const serviceKey = Deno.env.get("SUPABASE_SERVICE_ROLE_KEY");
    const projectId = Deno.env.get("FIREBASE_PROJECT_ID");
    const clientEmail = Deno.env.get("FIREBASE_CLIENT_EMAIL");
    const privateKey = Deno.env.get("FIREBASE_PRIVATE_KEY");
    if (!url || !anonKey || !serviceKey) throw new Error("Configuration Supabase manquante");

    const authorization = req.headers.get("Authorization") ?? "";
    const bearer = authorization.replace(/^Bearer\s+/i, "");
    if (!bearer) return json({ error: "Authentification requise" }, 401);
    const isServiceRole = bearer === serviceKey;
    const authClient = createClient(url, anonKey, {
      global: { headers: { Authorization: authorization } },
      auth: { persistSession: false, autoRefreshToken: false },
    });
    let userId: string | null = null;
    if (!isServiceRole) {
      const { data: { user }, error } = await authClient.auth.getUser();
      if (error || !user) return json({ error: "Session invalide" }, 401);
      userId = user.id;
    }

    const admin = createClient(url, serviceKey, {
      auth: { persistSession: false, autoRefreshToken: false },
    });
    const body = await req.json();
    const eventType = String(body.event_type ?? "");

    if (eventType === "register" || eventType === "unregister") {
      if (!userId) return json({ error: "Action réservée à un utilisateur connecté" }, 403);
      const token = String(body.token ?? "").trim();
      if (!token || token.length > 4096) return json({ error: "Token FCM invalide" }, 400);
      if (eventType === "unregister") {
        const { error } = await admin.from("push_tokens").delete()
          .eq("user_id", userId).eq("token", token);
        if (error) throw error;
        return json({ success: true });
      }
      const platform = ["android", "ios", "web"].includes(String(body.platform))
        ? String(body.platform) : "android";
      // Upsert makes token registration idempotent when app startup and
      // onTokenRefresh race, and moves a token to the currently signed-in user.
      const { error: upsertError } = await admin.from("push_tokens").upsert({
        token,
        user_id: userId,
        platform,
        updated_at: new Date().toISOString(),
      }, { onConflict: "token" });
      if (upsertError) throw upsertError;
      return json({ success: true });
    }

    if (!projectId || !clientEmail || !privateKey) {
      return json({ error: "Secrets Firebase manquants côté serveur" }, 503);
    }

    let targetUserId = "";
    let entityId = "";
    let title = "";
    let messageBody = "";
    let data: Record<string, string> = {};
    let actionUrl: string | null = null;

    if (eventType === "message") {
      if (!userId) return json({ error: "Authentification requise" }, 401);
      const messageId = String(body.message_id ?? "");
      const { data: message, error } = await admin.from("messages")
        .select("id,sender_id,receiver_id,content,attachment_path,conversation_id")
        .eq("id", messageId).maybeSingle();
      if (error || !message) return json({ error: "Message introuvable" }, 404);
      if (message.sender_id !== userId) return json({ error: "Action non autorisée" }, 403);
      targetUserId = message.receiver_id;
      entityId = message.id;
      title = "Nouveau message";
      messageBody = "Vous avez reçu un nouveau message. Ouvrez Yonwa pour le consulter.";
      data = { type: "message", message_id: message.id, conversation_id: message.conversation_id };
      actionUrl = "/messages";
    } else if (eventType === "booking") {
      const bookingId = String(body.booking_id ?? "");
      const { data: booking, error } = await admin.from("bookings")
        .select("id,user_id,experience_id,experience_title")
        .eq("id", bookingId).maybeSingle();
      if (error || !booking) return json({ error: "Réservation introuvable" }, 404);
      if (!isServiceRole && booking.user_id !== userId) {
        return json({ error: "Action non autorisée" }, 403);
      }
      const { data: experience } = await admin.from("experiences")
        .select("guide_id,title").eq("id", booking.experience_id).maybeSingle();
      if (!experience?.guide_id) return json({ success: true, sent: 0, reason: "artisan_not_found" });
      targetUserId = experience.guide_id;
      entityId = booking.id;
      title = "Nouvelle réservation";
      messageBody = `Une réservation a été effectuée pour ${experience.title ?? booking.experience_title ?? "votre expérience"}.`;
      data = { type: "booking", booking_id: booking.id, experience_id: booking.experience_id };
      actionUrl = "/bookings";
    } else if (eventType === "booking_confirmation") {
      if (!userId && !isServiceRole) return json({ error: "Authentification requise" }, 401);
      const bookingId = String(body.booking_id ?? "");
      const { data: booking, error } = await admin.from("bookings")
        .select("id,user_id").eq("id", bookingId).maybeSingle();
      if (error || !booking) return json({ error: "Réservation introuvable" }, 404);
      if (!isServiceRole && booking.user_id !== userId) {
        return json({ error: "Action non autorisée" }, 403);
      }
      targetUserId = booking.user_id;
      entityId = booking.id;
      title = "Réservation enregistrée";
      messageBody = "Votre réservation est enregistrée. Retrouvez les détails et vos billets dans Yonwa.";
      data = { type: "booking", booking_id: booking.id };
      actionUrl = "/bookings";
    } else {
      return json({ error: "Type de notification inconnu" }, 400);
    }

    const { error: dispatchError } = await admin.from("push_dispatches").insert({
      event_type: eventType,
      entity_id: entityId,
    });
    if (dispatchError?.code === "23505") {
      return json({ success: true, sent: 0, duplicate: true });
    }
    if (dispatchError) throw dispatchError;

    const { error: notificationError } = await admin.from("notifications").insert({
      user_id: targetUserId,
      type: eventType,
      title,
      body: messageBody,
      data,
      action_url: actionUrl,
    });
    if (notificationError) throw notificationError;

    const accessToken = await getGoogleAccessToken(projectId, clientEmail, privateKey);
    const sent = await sendToUser(admin, projectId, accessToken, targetUserId, title, messageBody, data);
    return json({ success: true, sent });
  } catch (error) {
    // Avoid logging PostgREST details: unique-key errors can contain raw FCM tokens.
    console.error("dispatch-push", error instanceof Error ? error.message : "Unexpected dispatch error");
    return json({ error: error instanceof Error ? error.message : "Erreur d'envoi" }, 500);
  }
});
