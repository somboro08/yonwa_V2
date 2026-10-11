import { useEffect, useState } from "react";
import { createFileRoute } from "@tanstack/react-router";
import { getSupabase } from "@/lib/yonwa/supabase";
import { Button } from "@/components/ui/button";

export const Route = createFileRoute("/pay/$token" as any)({ component: ParticipantPayment });

type PaymentInfo = { booking_id: string; experience_title: string; experience_image_url: string; date: string; amount: number; participant_index: number };
declare global { interface Window { openKkiapayWidget?: (options: Record<string, unknown>) => void; addSuccessListener?: (callback: (event: { transactionId?: string }) => void) => void; addFailedListener?: (callback: (event: unknown) => void) => void } }

function ParticipantPayment() {
  const { token } = Route.useParams();
  const [info, setInfo] = useState<PaymentInfo | null>(null);
  const [error, setError] = useState("");
  const [busy, setBusy] = useState(false);
  const [paid, setPaid] = useState(false);
  useEffect(() => {
    let alive = true;
    const script = document.createElement("script"); script.src = "https://cdn.kkiapay.me/k.js"; script.async = true; document.head.appendChild(script);
    const sb = getSupabase();
    if (!sb) { setError("Le paiement est momentanément indisponible."); return () => { alive = false; script.remove(); }; }
    void sb.functions.invoke("init_participant_payment", { body: { payment_link_token: token } }).then(({ data, error: invokeError }) => {
      if (!alive) return;
      if (invokeError || data?.error) setError(data?.error ?? "Ce lien de paiement est invalide ou expiré."); else setInfo(data as PaymentInfo);
    });
    return () => { alive = false; script.remove(); };
  }, [token]);
  async function pay() {
    const sb = getSupabase();
    const key = import.meta.env.VITE_KKIAPAY_PUBLIC_KEY as string | undefined;
    if (!sb || !key) { setError("Le paiement n’est pas encore configuré sur ce site."); return; }
    const paymentInfo = info;
    if (!paymentInfo) { setError("Les détails de cette réservation sont indisponibles."); return; }
    if (!window.openKkiapayWidget) { setError("La fenêtre de paiement n’est pas prête. Réessaie dans un instant."); return; }
    setBusy(true); setError("");
    window.addSuccessListener?.(async (event) => {
      if (!event?.transactionId) { setBusy(false); setError("Référence de paiement manquante."); return; }
      const { data, error: verifyError } = await sb.functions.invoke("verify_payment", { body: { transaction_id: event.transactionId, payment_link_token: token } });
      setBusy(false);
      if (verifyError || data?.error) setError(data?.error ?? "La confirmation du paiement a échoué."); else setPaid(true);
    });
    window.addFailedListener?.(() => { setBusy(false); setError("Le paiement n’a pas abouti. Tu peux réessayer."); });
    window.openKkiapayWidget({ amount: paymentInfo.amount, key, sandbox: (import.meta.env.VITE_KKIAPAY_SANDBOX as string | undefined) !== "false", theme: "#1B6B56", reason: `Yonwa • ${paymentInfo.experience_title}` });
  }
  return <main className="mx-auto flex min-h-[75vh] max-w-lg items-center px-4 py-12"><section className="w-full overflow-hidden rounded-3xl bg-surface shadow-[var(--shadow-border)]">{info?.experience_image_url ? <img src={info.experience_image_url} alt="" className="h-48 w-full object-cover" /> : null}<div className="p-6"><p className="text-xs font-semibold uppercase tracking-[.16em] text-primary">Paiement Yonwa</p><h1 className="mt-2 font-display text-2xl">{paid ? "Place confirmée" : info?.experience_title ?? "Règlement de la réservation"}</h1>{paid ? <p className="mt-3 text-sm text-muted">Le paiement est confirmé. Ton billet est prêt dans l’application Yonwa ou dans ton espace web.</p> : info ? <><p className="mt-2 text-sm text-muted">Participant {info.participant_index} · {new Date(info.date).toLocaleDateString("fr-FR")}</p><p className="mt-6 text-3xl font-semibold">{new Intl.NumberFormat("fr-FR").format(info.amount)} FCFA</p><Button className="mt-6 w-full" size="lg" onClick={() => void pay()} disabled={busy}>{busy ? "Paiement en cours…" : "Payer cette place"}</Button></> : <p className="mt-3 text-sm text-muted">{error || "Chargement du paiement…"}</p>}{error && info ? <p role="alert" className="mt-3 text-sm text-red-600">{error}</p> : null}<p className="mt-5 text-center text-xs text-muted">Paiement sécurisé · Yonwa</p></div></section></main>;
}
