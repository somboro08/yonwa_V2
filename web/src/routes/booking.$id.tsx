import { useState } from "react";
import { createFileRoute, Link, useNavigate } from "@tanstack/react-router";
import { ArrowLeft01Icon, AiChat01Icon, Calendar03Icon, Clock01Icon, UserGroupIcon } from "@/lib/hi";
import { Hi } from "@/lib/icons";
import { useYonwa, type YonwaState } from "@/lib/yonwa/store";
import type { Booking } from "@/lib/yonwa/types";
import { cancelBookingInDb, getOrCreateConversation } from "@/lib/yonwa/supabase";
import { formatDate, formatFcfa } from "@/lib/yonwa/format";
import { Button } from "@/components/ui/button";
import { toast } from "sonner";

export const Route = createFileRoute("/booking/$id")({ component: BookingDetailPage });

function BookingDetailPage() {
  const { id } = Route.useParams();
  const navigate = useNavigate();
  const user = useYonwa((state: YonwaState) => state.user);
  const bookings = useYonwa((state: YonwaState) => state.bookings);
  const experiences = useYonwa((state: YonwaState) => state.experiences);
  const cancelLocal = useYonwa((state: YonwaState) => state.cancelBooking);
  const [busy, setBusy] = useState(false);
  const booking = bookings.find((item: Booking) => item.id === id);

  if (!booking) return <div className="px-6 py-16 text-center"><p className="font-display text-2xl">Réservation introuvable</p><Link to="/bookings" className="mt-4 inline-block text-sm text-primary">Retour aux réservations</Link></div>;
  const currentBooking = booking;

  const experience = experiences.find((item) => item.id === booking.experienceId);
  async function cancel() {
    if (busy) return;
    setBusy(true);
    try { if (!await cancelBookingInDb(currentBooking.id)) throw new Error("Annulation impossible"); cancelLocal(currentBooking.id); toast.success("Réservation annulée."); }
    catch (error) { toast.error(error instanceof Error ? error.message : "Annulation impossible."); }
    finally { setBusy(false); }
  }
  async function openChat() {
    if (!user || !experience?.guideId) { toast("Connecte-toi pour contacter l’artisan."); return; }
    try { const conversation = await getOrCreateConversation({ bookingId: currentBooking.id, experienceId: currentBooking.experienceId, experienceTitle: currentBooking.experienceTitle, participantOne: user.id, participantTwo: experience.guideId, participantTwoName: experience.guideName }); void navigate({ to: "/conversation/$id", params: { id: conversation.id } }); }
    catch (error) { toast.error(error instanceof Error ? error.message : "Conversation impossible à ouvrir."); }
  }

  return <div className="px-4 pt-6 md:px-8"><div className="mx-auto max-w-2xl"><Link to="/bookings" className="inline-flex items-center gap-2 text-sm text-muted hover:text-fg"><Hi icon={ArrowLeft01Icon} size={16} />Retour aux réservations</Link><div className="mt-6 overflow-hidden rounded-[28px] bg-surface shadow-[var(--shadow-border)]"><img src={currentBooking.experienceImageUrl} alt="" className="h-48 w-full object-cover" /><div className="p-6"><div className="flex flex-wrap items-start justify-between gap-3"><div><p className="text-xs uppercase tracking-wide text-muted">Réservation #{currentBooking.id.slice(0, 8).toUpperCase()}</p><h1 className="mt-1 font-display text-2xl font-medium">{currentBooking.experienceTitle}</h1></div><span className="rounded-full bg-primary/10 px-3 py-1 text-xs font-medium text-primary">{currentBooking.status}</span></div><div className="mt-6 space-y-3 rounded-2xl bg-raised p-4 text-sm"><Info icon={Calendar03Icon} label="Date" value={formatDate(currentBooking.date)} /><Info icon={Clock01Icon} label="Créneau" value={currentBooking.slot} /><Info icon={UserGroupIcon} label="Participants" value={`${currentBooking.participants}`} /><Info label="Paiement" value={currentBooking.paymentMethod === "mobile" ? "Mobile money" : "Espèces"} /><Info label="Total" value={formatFcfa(currentBooking.totalFcfa)} /></div><div className="mt-6 flex flex-wrap gap-3"><Link to="/ticket/$id" params={{ id: currentBooking.id }} className="flex-1"><Button className="w-full">Voir le ticket QR</Button></Link><Button variant="outline" className="flex-1 gap-2" onClick={() => void openChat()}><Hi icon={AiChat01Icon} size={16} />Contacter l’artisan</Button></div>{currentBooking.status !== "annulée" ? <Button variant="ghost" className="mt-3 w-full text-danger" disabled={busy} onClick={() => void cancel()}>{busy ? "Annulation…" : "Annuler la réservation"}</Button> : null}</div></div></div></div>;
}

function Info({ icon, label, value }: { icon?: Parameters<typeof Hi>[0]["icon"]; label: string; value: string }) { return <div className="flex items-center justify-between gap-4"><span className="inline-flex items-center gap-2 text-muted">{icon ? <Hi icon={icon} size={16} /> : null}{label}</span><span className="text-right font-medium">{value}</span></div>; }
