import { createClient } from "https://esm.sh/@supabase/supabase-js@2";
import nodemailer from "npm:nodemailer@6.10.1";

const corsHeaders = {
  "Access-Control-Allow-Origin": Deno.env.get("WAITLIST_ALLOWED_ORIGIN") ?? "*",
  "Access-Control-Allow-Headers": "authorization, x-client-info, apikey, content-type",
  "Access-Control-Allow-Methods": "POST, OPTIONS",
  "Content-Type": "application/json",
};

const json = (status: number, body: Record<string, unknown>) =>
  new Response(JSON.stringify(body), { status, headers: corsHeaders });

Deno.serve(async (req) => {
  if (req.method === "OPTIONS") return new Response("ok", { headers: corsHeaders });
  if (req.method !== "POST") return json(405, { error: "Méthode non autorisée." });

  try {
    const body = await req.json();
    // Honeypot: bots that fill the hidden field receive a neutral success response.
    if (body.website) return json(200, { ok: true });
    const firstName = String(body.firstName ?? "").trim();
    const lastName = String(body.lastName ?? "").trim();
    const email = String(body.email ?? "").trim().toLowerCase();
    const whatsapp = String(body.whatsapp ?? "").trim();
    const experience = String(body.experience ?? "").trim();
    const wantsUpdates = body.updates !== false;

    if (!firstName || firstName.length > 80 || !lastName || lastName.length > 80 ||
        !/^[^\s@]+@[^\s@]+\.[^\s@]+$/.test(email) || email.length > 254 ||
        whatsapp.length > 30 || !experience || experience.length > 120) {
      return json(400, { error: "Veuillez vérifier les champs obligatoires du formulaire." });
    }

    const supabaseUrl = Deno.env.get("SUPABASE_URL");
    const serviceKey = Deno.env.get("SUPABASE_SERVICE_ROLE_KEY");
    if (!supabaseUrl || !serviceKey) throw new Error("Configuration Supabase incomplète.");
    const supabase = createClient(supabaseUrl, serviceKey, { auth: { persistSession: false } });

    const { data: signup, error: insertError } = await supabase.from("waitlist_signups").insert({
      first_name: firstName, last_name: lastName, email, whatsapp: whatsapp || null,
      experience, wants_updates: wantsUpdates,
    }).select("id, first_name, last_name, email").single();

    if (insertError?.code === "23505") return json(409, { error: "Cette adresse e-mail est déjà inscrite à la liste d'attente." });
    if (insertError || !signup) throw insertError ?? new Error("Inscription impossible.");

    const { error: publicError } = await supabase.from("waitlist_public").insert({
      id: signup.id, first_name: signup.first_name, last_initial: signup.last_name.charAt(0).toUpperCase(),
    });
    if (publicError) {
      await supabase.from("waitlist_signups").delete().eq("id", signup.id);
      throw new Error("Impossible de publier votre inscription. Veuillez réessayer.");
    }

    let emailSent = false;
    const smtpUser = Deno.env.get("GOOGLE_SMTP_USER");
    const smtpPassword = Deno.env.get("GOOGLE_SMTP_APP_PASSWORD");
    if (smtpUser && smtpPassword) {
      try {
        const transporter = nodemailer.createTransport({
          host: "smtp.gmail.com", port: 465, secure: true,
          auth: { user: smtpUser, pass: smtpPassword },
        });
        await transporter.sendMail({
          from: { name: Deno.env.get("WAITLIST_FROM_NAME") ?? "Yonwa", address: smtpUser },
          to: signup.email,
          subject: "Bienvenue dans les premières expériences Yonwa 🌿",
          text: `Bonjour ${signup.first_name},

Votre inscription à la liste d'attente Yonwa est bien confirmée.

Merci d'avoir choisi de faire partie des premières personnes qui découvriront Yonwa. Nous avons hâte de vous faire vivre cette expérience.

À très bientôt,
L'équipe Yonwa`,
          html: `<div style="font-family:Arial,sans-serif;background:#f7f6f0;padding:36px 16px;color:#292e24"><div style="max-width:540px;margin:auto;background:#fff;padding:36px;border:1px solid #e7e9df"><p style="color:#83916b;letter-spacing:3px;font-size:12px;font-weight:bold">YONWA</p><h1 style="font-size:28px;font-weight:500">Bienvenue, ${escapeHtml(signup.first_name)}.</h1><p style="line-height:1.8;color:#62695a">Votre inscription à la liste d'attente Yonwa est bien confirmée.</p><p style="line-height:1.8;color:#62695a">Merci d'avoir choisi de faire partie des premières personnes qui découvriront Yonwa. Nous avons hâte de vous faire vivre cette expérience.</p><p style="margin-top:32px;color:#83916b">À très bientôt,<br/>L'équipe Yonwa</p></div></div>`,
        });
        emailSent = true;
      } catch (mailError) {
        console.error("waitlist confirmation email failed", mailError);
      }
    } else {
      console.warn("Google SMTP secrets are missing; registration saved without confirmation email.");
    }

    return json(201, { ok: true, emailSent });
  } catch (error) {
    console.error("waitlist-register error", error);
    return json(500, { error: "Une erreur est survenue. Veuillez réessayer dans quelques instants." });
  }
});

function escapeHtml(value: string) {
  return value.replace(/[&<>"']/g, (char) => ({ "&": "&amp;", "<": "&lt;", ">": "&gt;", '"': "&quot;", "'": "&#39;" })[char] ?? char);
}
