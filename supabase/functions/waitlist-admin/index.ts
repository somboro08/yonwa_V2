import { createClient } from "https://esm.sh/@supabase/supabase-js@2";
import nodemailer from "npm:nodemailer@6.10.1";

const corsHeaders = {
  "Access-Control-Allow-Origin": "*",
  "Access-Control-Allow-Headers": "authorization, x-client-info, apikey, content-type",
  "Access-Control-Allow-Methods": "POST, OPTIONS",
  "Content-Type": "application/json",
};

const json = (status: number, body: Record<string, unknown>) =>
  new Response(JSON.stringify(body), { status, headers: corsHeaders });

Deno.serve(async (req: Request) => {
  if (req.method === "OPTIONS") return new Response("ok", { headers: corsHeaders });
  if (req.method !== "POST") return json(405, { error: "Méthode non autorisée." });

  try {
    const authorization = req.headers.get("Authorization") ?? "";
    const token = authorization.replace(/^Bearer\s+/i, "").trim();
    if (!token) return json(401, { error: "Authentification requise." });

    const url = Deno.env.get("SUPABASE_URL");
    const anonKey = Deno.env.get("SUPABASE_ANON_KEY");
    const serviceKey = Deno.env.get("SUPABASE_SERVICE_ROLE_KEY");
    if (!url || !anonKey || !serviceKey) throw new Error("Configuration Supabase incomplète.");

    const authClient = createClient(url, anonKey, {
      auth: { persistSession: false, autoRefreshToken: false },
      global: { headers: { Authorization: `Bearer ${token}` } },
    });
    const { data: userData, error: authError } = await authClient.auth.getUser(token);
    if (authError || !userData.user) return json(401, { error: "Session invalide ou expirée." });

    const adminClient = createClient(url, serviceKey, {
      auth: { persistSession: false, autoRefreshToken: false },
    });
    const { data: profile, error: profileError } = await adminClient
      .from("profiles").select("is_admin").eq("id", userData.user.id).maybeSingle();
    if (profileError || profile?.is_admin !== true) {
      return json(403, { error: "Accès réservé aux administrateurs Yonwa." });
    }

    const body = await req.json();
    if (body.action === "list") {
      const offset = Math.max(0, Number(body.offset) || 0);
      const limit = Math.min(50, Math.max(1, Number(body.limit) || 50));
      const { data, error, count } = await adminClient
        .from("waitlist_signups")
        .select("id, first_name, last_name, email, whatsapp, experience, wants_updates, created_at", { count: "exact" })
        .order("created_at", { ascending: false })
        .range(offset, offset + limit - 1);
      if (error) throw error;
      const { count: optedInCount, error: optedError } = await adminClient
        .from("waitlist_signups").select("id", { count: "exact", head: true }).eq("wants_updates", true);
      if (optedError) throw optedError;
      return json(200, { signups: data ?? [], total: count ?? 0, optedIn: optedInCount ?? 0, offset, limit });
    }

    if (body.action === "send") {
      const ids = Array.isArray(body.ids) ? [...new Set(body.ids.map((id: unknown) => String(id)))] : [];
      const subject = String(body.subject ?? "").trim();
      const html = String(body.html ?? "");
      if (!ids.length || ids.length > 50) return json(400, { error: "Sélectionnez entre 1 et 50 destinataires par envoi." });
      if (!subject || subject.length > 180) return json(400, { error: "Le sujet est obligatoire (180 caractères maximum)." });
      if (!html.trim() || html.length > 100000) return json(400, { error: "Le contenu HTML est vide ou trop volumineux (100 Ko maximum)." });

      const smtpUser = Deno.env.get("GOOGLE_SMTP_USER");
      const smtpPassword = Deno.env.get("GOOGLE_SMTP_APP_PASSWORD");
      if (!smtpUser || !smtpPassword) return json(503, { error: "Le service e-mail n'est pas configuré sur Supabase." });

      const { data: recipients, error: recipientsError } = await adminClient
        .from("waitlist_signups")
        .select("id, first_name, last_name, email")
        .in("id", ids)
        .eq("wants_updates", true);
      if (recipientsError) throw recipientsError;
      if (!recipients?.length) return json(400, { error: "Aucun destinataire sélectionné n'a accepté les actualités Yonwa." });

      const transporter = nodemailer.createTransport({
        host: "smtp.gmail.com", port: 465, secure: true,
        auth: { user: smtpUser, pass: smtpPassword },
      });
      const fromName = Deno.env.get("WAITLIST_FROM_NAME") ?? "Yonwa";
      const plainText = html
        .replace(/<(style|script)[^>]*>[\s\S]*?<\/\1>/gi, " ")
        .replace(/<\/(p|div|h[1-6]|li|tr)>/gi, "\n")
        .replace(/<br\s*\/?>/gi, "\n")
        .replace(/<[^>]+>/g, " ")
        .replace(/&nbsp;/gi, " ")
        .replace(/&amp;/gi, "&")
        .replace(/&lt;/gi, "<")
        .replace(/&gt;/gi, ">")
        .replace(/&quot;/gi, '"')
        .replace(/&#39;/gi, "'")
        .replace(/[ \t]+/g, " ")
        .trim();

      let sent = 0;
      const failures: string[] = [];
      for (const recipient of recipients) {
        const values = {
          first_name: recipient.first_name ?? "",
          last_name: recipient.last_name ?? "",
          email: recipient.email ?? "",
        };
        const personalizedHtml = html.replace(/\{\{\s*(first_name|last_name|email)\s*\}\}/g,
          (_match: string, key: keyof typeof values) => escapeHtml(values[key]));
        const personalizedText = plainText
          .replace(/\{\{\s*first_name\s*\}\}/g, values.first_name)
          .replace(/\{\{\s*last_name\s*\}\}/g, values.last_name)
          .replace(/\{\{\s*email\s*\}\}/g, values.email);
        const personalizedSubject = subject
          .replace(/\{\{\s*first_name\s*\}\}/g, values.first_name)
          .replace(/\{\{\s*last_name\s*\}\}/g, values.last_name);
        try {
          await transporter.sendMail({
            from: { name: fromName, address: smtpUser },
            to: recipient.email,
            subject: personalizedSubject,
            text: personalizedText,
            html: personalizedHtml,
          });
          sent++;
        } catch (mailError) {
          console.error("waitlist campaign delivery failed", recipient.id, mailError);
          failures.push(recipient.email);
        }
      }
      return json(200, { ok: true, sent, failed: failures.length, failedRecipients: failures, skipped: ids.length - recipients.length });
    }

    return json(400, { error: "Action inconnue." });
  } catch (error) {
    console.error("waitlist-admin error", error);
    return json(500, { error: "Une erreur est survenue lors du traitement de la demande." });
  }
});

function escapeHtml(value: string) {
  return value.replace(/[&<>"']/g, (char) => ({
    "&": "&amp;", "<": "&lt;", ">": "&gt;", '"': "&quot;", "'": "&#39;",
  }[char] ?? char));
}
