import { useEffect, useMemo, useState } from "react";
import { Link } from "@tanstack/react-router";
import { getSupabase } from "@/lib/yonwa/supabase";
import { Button } from "@/components/ui/button";
import { Input, Label } from "@/components/ui/input";

type Row = Record<string, unknown>;
type Finance = { bookings: Row[]; links: Row[]; payouts: Row[]; refunds: Row[] };
const money = (value: unknown) => `${Number(value ?? 0).toLocaleString("fr-FR")} FCFA`;
const date = (value: unknown) => value ? new Date(String(value)).toLocaleDateString("fr-FR", { day: "2-digit", month: "short", year: "numeric" }) : "";

export function ArtisanBalancePanel({ userId }: { userId: string }) {
  const sb = useMemo(() => getSupabase(), []);
  const [finance, setFinance] = useState<Finance>({ bookings: [], links: [], payouts: [], refunds: [] });
  const [loading, setLoading] = useState(true);
  const [tab, setTab] = useState<"withdrawals" | "transactions" | "unpaid">("transactions");
  const [showForm, setShowForm] = useState(false);
  const [amount, setAmount] = useState("");
  const [method, setMethod] = useState<"mobile_money" | "bank_account">("mobile_money");
  const [destinationName, setDestinationName] = useState("");
  const [phone, setPhone] = useState("");
  const [bank, setBank] = useState("");
  const [account, setAccount] = useState("");
  const [saving, setSaving] = useState(false);
  const [error, setError] = useState("");

  async function load() {
    if (!sb) { setLoading(false); return; }
    setLoading(true);
    try {
      const { data: bookings, error: bookingError } = await sb.from("bookings")
        .select("id,experience_id,experience_title,experience_image_url,user_id,full_name,phone,participants,date,total_fcfa,status,payment_method,payment_status,kkiapay_transaction_id,created_at,experiences!inner(guide_id)")
        .eq("experiences.guide_id", userId).order("created_at", { ascending: false });
      if (bookingError) throw bookingError;
      const ids = (bookings ?? []).map((row) => String(row.id));
      const [linksResult, payoutsResult, refundsResult] = await Promise.all([
        ids.length ? sb.from("booking_payment_links").select("*").in("booking_id", ids).order("participant_index") : Promise.resolve({ data: [], error: null }),
        sb.from("artisan_payout_requests").select("*").eq("artisan_id", userId).order("created_at", { ascending: false }),
        sb.from("booking_refunds").select("*, bookings!inner(experience_id,experience_title)").eq("artisan_id", userId).order("created_at", { ascending: false }),
      ]);
      if (linksResult.error) throw linksResult.error;
      if (payoutsResult.error) throw payoutsResult.error;
      if (refundsResult.error) throw refundsResult.error;
      setFinance({ bookings: bookings ?? [], links: linksResult.data ?? [], payouts: payoutsResult.data ?? [], refunds: refundsResult.data ?? [] });
    } catch (loadError) { setError(loadError instanceof Error ? loadError.message : "Impossible de charger le solde."); }
    finally { setLoading(false); }
  }
  useEffect(() => { void load(); }, [userId]);

  const balance = useMemo(() => {
    const linkedBookingIds = new Set(finance.links.map((link) => String(link.booking_id)));
    const cashSettled = finance.links.filter((link) => link.status === "paid").reduce((sum, link) => sum + Number(link.amount_fcfa ?? 0), 0);
    const paid = cashSettled + finance.bookings.filter((b) => !linkedBookingIds.has(String(b.id)) && b.status === "paid" && ["success", "completed"].includes(String(b.payment_status))).reduce((sum, b) => sum + Number(b.total_fcfa ?? 0), 0);
    const refunds = finance.refunds.filter((r) => r.status === "completed").reduce((sum, r) => sum + Number(r.amount_fcfa ?? 0), 0);
    const reserved = finance.payouts.filter((p) => ["requested", "processing", "paid"].includes(String(p.status))).reduce((sum, p) => sum + Number(p.amount_fcfa ?? 0), 0);
    return paid - refunds - reserved;
  }, [finance]);

  async function requestWithdrawal(event: React.FormEvent) {
    event.preventDefault();
    if (!sb) return;
    setSaving(true); setError("");
    try {
      const { error: rpcError } = await sb.rpc("request_artisan_payout", {
        p_amount_fcfa: Number(amount), p_method: method, p_destination_name: destinationName.trim(),
        p_destination_phone: method === "mobile_money" ? phone.trim() : null,
        p_destination_bank: method === "bank_account" ? bank.trim() : null,
        p_destination_account: method === "bank_account" ? account.trim() : null,
      });
      if (rpcError) throw rpcError;
      setShowForm(false); setAmount(""); setDestinationName(""); setPhone(""); setBank(""); setAccount("");
      await load();
    } catch (requestError) { setError(requestError instanceof Error ? requestError.message : "La demande n’a pas abouti."); }
    finally { setSaving(false); }
  }

  if (loading) return <div className="py-12 text-center text-sm text-muted">Chargement du solde…</div>;
  const due = finance.bookings.filter((booking) => booking.status !== "paid" && ["cash", "espèces", "especes", "cash_on_site"].includes(String(booking.payment_method)));
  const statusLabel: Record<string, string> = { requested: "Demandé", processing: "En cours", paid: "Versé", completed: "Terminé", rejected: "Refusé", pending: "En attente" };
  return <div className="pb-8">
    <section className="rounded-[24px] bg-gradient-to-br from-[#172b45] to-[#315777] p-5 text-white shadow-lg sm:p-7">
      <p className="text-[11px] font-semibold tracking-[.18em] text-white/65">SOLDE DISPONIBLE</p>
      <p className="mt-2 font-display text-3xl font-semibold">{money(balance)}</p>
      <p className="mt-1 text-xs text-white/65">Recettes encaissées, remboursements et retraits réservés inclus.</p>
      <Button className="mt-5 bg-white text-[#172b45] hover:bg-white/90" disabled={balance <= 0} onClick={() => { setAmount(String(balance)); setShowForm((value) => !value); }}>Demander un retrait</Button>
    </section>

    {showForm ? <form onSubmit={(event) => void requestWithdrawal(event)} className="mt-4 space-y-3 rounded-2xl border border-border bg-surface p-4">
      <div><Label htmlFor="payout-amount">Montant à retirer (FCFA)</Label><Input id="payout-amount" type="number" min="1" max={balance} required value={amount} onChange={(e) => setAmount(e.target.value)} /></div>
      <div><Label htmlFor="payout-name">Nom du bénéficiaire</Label><Input id="payout-name" required value={destinationName} onChange={(e) => setDestinationName(e.target.value)} /></div>
      <div><Label htmlFor="payout-method">Destination</Label><select id="payout-method" className="mt-1.5 h-11 w-full rounded-xl border border-border bg-bg px-3 text-sm" value={method} onChange={(e) => setMethod(e.target.value as typeof method)}><option value="mobile_money">Mobile Money</option><option value="bank_account">Compte bancaire</option></select></div>
      {method === "mobile_money" ? <div><Label htmlFor="payout-phone">Numéro Mobile Money</Label><Input id="payout-phone" type="tel" required value={phone} onChange={(e) => setPhone(e.target.value)} /></div> : <div className="grid gap-3 sm:grid-cols-2"><div><Label htmlFor="payout-bank">Banque</Label><Input id="payout-bank" required value={bank} onChange={(e) => setBank(e.target.value)} /></div><div><Label htmlFor="payout-account">Numéro de compte</Label><Input id="payout-account" required value={account} onChange={(e) => setAccount(e.target.value)} /></div></div>}
      <p className="text-xs text-muted">La demande est suivie dans Yonwa. L’équipe confirme le reversement et son numéro de référence.</p>
      {error ? <p role="alert" className="text-sm text-red-700">{error}</p> : null}
      <div className="flex gap-2"><Button type="submit" disabled={saving}>{saving ? "Envoi…" : "Confirmer le retrait"}</Button><Button type="button" variant="outline" onClick={() => setShowForm(false)}>Annuler</Button></div>
    </form> : null}

    {error && !showForm ? <p role="alert" className="mt-3 text-sm text-red-700">{error}</p> : null}
    <div className="mt-5 flex gap-2 overflow-x-auto border-b border-border pb-2">
      {([["withdrawals", "Retraits"], ["transactions", "Paiements & remboursements"], ["unpaid", "À encaisser"]] as const).map(([key, label]) => <button key={key} type="button" onClick={() => setTab(key)} className={`shrink-0 rounded-full px-3.5 py-2 text-xs font-medium ${tab === key ? "bg-fg text-bg" : "bg-raised text-muted"}`}>{label}</button>)}
    </div>

    {tab === "withdrawals" ? <LedgerRows rows={finance.payouts} empty="Tes demandes de retrait apparaîtront ici." title={(r) => `${money(r.amount_fcfa)} · ${r.payout_method === "mobile_money" ? "Mobile Money" : "Compte bancaire"}`} subtitle={(r) => `${String(r.destination_name ?? "")} · ${date(r.created_at)}`} statusLabel={statusLabel} details={(r) => [r.destination_phone, r.destination_account, r.admin_message, r.provider_reference].filter(Boolean).join(" · ")} /> : null}
    {tab === "transactions" ? <Transactions bookings={finance.bookings.filter((b) => b.status === "paid")} links={finance.links} refunds={finance.refunds} statusLabel={statusLabel} /> : null}
    {tab === "unpaid" ? <UnpaidBookings bookings={due} links={finance.links} /> : null}
  </div>;
}

function LedgerRows({ rows, empty, title, subtitle, statusLabel, details }: { rows: Row[]; empty: string; title: (r: Row) => string; subtitle: (r: Row) => string; statusLabel: Record<string,string>; details: (r: Row) => string }) {
  if (!rows.length) return <Empty text={empty} />;
  return <div className="mt-3 space-y-2">{rows.map((row) => <details key={String(row.id)} className="rounded-2xl bg-surface p-4 shadow-[var(--shadow-border)]"><summary className="flex cursor-pointer list-none items-center justify-between gap-3"><span className="min-w-0"><span className="block truncate text-sm font-medium">{title(row)}</span><span className="mt-1 block text-xs text-muted">{subtitle(row)}</span></span><span className="shrink-0 rounded-full bg-raised px-2.5 py-1 text-[11px]">{statusLabel[String(row.status)] ?? String(row.status)}</span></summary>{details(row) ? <p className="mt-3 break-words border-t border-border pt-3 text-xs text-muted">{details(row)}</p> : null}</details>)}</div>;
}

function Transactions({ bookings, links, refunds, statusLabel }: { bookings: Row[]; links: Row[]; refunds: Row[]; statusLabel: Record<string,string> }) {
  const linkedIds = new Set(links.map((link) => String(link.booking_id)));
  const rows: Row[] = [...bookings.filter((booking) => !linkedIds.has(String(booking.id))).map((booking) => ({ ...booking, ledger_kind: "payment" })), ...links.filter((link) => link.status === "paid").map((link) => { const booking = bookings.find((item) => String(item.id) === String(link.booking_id)); return { ...booking, ...link, experience_id: booking?.experience_id, experience_title: booking?.experience_title, ledger_kind: "payment", total_fcfa: link.amount_fcfa }; }), ...refunds.map((refund) => { const booking = refund.bookings as Row | undefined; return { ...refund, experience_id: booking?.experience_id, experience_title: booking?.experience_title, ledger_kind: "refund" }; })] as Row[];
  rows.sort((a,b) => Date.parse(String(b.created_at)) - Date.parse(String(a.created_at)));
  if (!rows.length) return <Empty text="Les paiements reçus et remboursements apparaîtront ici." />;
  return <div className="mt-3 space-y-2">{rows.map((row) => <Link key={`${row.ledger_kind}-${row.id}`} to="/experience/$id" params={{ id: String(row.experience_id ?? "") }} className="block rounded-2xl bg-surface p-4 shadow-[var(--shadow-border)]"><div className="flex items-center justify-between gap-3"><p className="truncate text-sm font-medium">{row.ledger_kind === "refund" ? "Remboursement client" : String(row.experience_title ?? "Réservation")}</p><span className="shrink-0 text-xs text-muted">{row.ledger_kind === "refund" ? statusLabel[String(row.status)] ?? String(row.status) : "Payé"}</span></div><p className={`mt-2 text-sm font-semibold ${row.ledger_kind === "refund" ? "text-red-700" : "text-primary"}`}>{row.ledger_kind === "refund" ? "− " : "+ "}{money(row.amount_fcfa ?? row.total_fcfa)}</p><p className="mt-1 text-xs text-muted">{date(row.created_at)} · Réf. {String(row.provider_reference ?? row.kkiapay_transaction_id ?? row.id).slice(0, 18)}</p></Link>)}</div>;
}

function UnpaidBookings({ bookings, links }: { bookings: Row[]; links: Row[] }) {
  const [copied, setCopied] = useState("");
  if (!bookings.length) return <Empty text="Aucune réservation à encaisser pour le moment." />;
  return <div className="mt-3 space-y-3">{bookings.map((booking) => {
    const participantLinks = links.filter((l) => l.booking_id === booking.id && l.status === "pending");
    return <article key={String(booking.id)} className="rounded-2xl bg-surface p-4 shadow-[var(--shadow-border)]"><p className="font-medium">{String(booking.experience_title ?? "Expérience")}</p><p className="mt-1 text-xs text-muted">{String(booking.full_name ?? "Client")} · {money(booking.total_fcfa)} · {String(booking.participants)} participant(s)</p><div className="mt-3 space-y-2">{participantLinks.map((link) => { const url = `${window.location.origin}/pay/${link.token}`; return <div key={String(link.id)} className="flex items-center justify-between gap-2 rounded-xl bg-raised px-3 py-2"><div className="min-w-0"><p className="text-xs font-medium">Participant {String(link.participant_index)} · {money(link.amount_fcfa)}</p><p className="truncate text-[11px] text-muted">Code privé · {String(link.token).slice(0, 8)}…</p></div><button type="button" className="rounded-lg bg-surface px-3 py-2 text-xs" onClick={() => void navigator.clipboard.writeText(url).then(() => setCopied(String(link.id)))}>{copied === link.id ? "Copié" : "Copier le lien"}</button></div>; })}</div></article>;
  })}</div>;
}

function Empty({ text }: { text: string }) { return <div className="mt-4 rounded-2xl bg-raised px-5 py-9 text-center text-sm text-muted">{text}</div>; }
