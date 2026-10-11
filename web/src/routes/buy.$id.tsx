import { useEffect, useState } from "react";
import { createFileRoute, Link, useNavigate } from "@tanstack/react-router";
import { ArrowLeft01Icon, Calendar03Icon } from "@/lib/hi";
import { Hi } from "@/lib/icons";
import { useYonwa, type YonwaState } from "@/lib/yonwa/store";
import { createBookingInDb, loadAvailableSlotsDetailed } from "@/lib/yonwa/supabase";
import type { AvailableSlot } from "@/lib/yonwa/types";
import { Button } from "@/components/ui/button";
import { Input, Label } from "@/components/ui/input";
import { formatFcfa } from "@/lib/yonwa/format";
import { toast } from "sonner";

export const Route = createFileRoute("/buy/$id")({ component: BuyPage });

function BuyPage() {
  const { id } = Route.useParams();
  const navigate = useNavigate();
  const user = useYonwa((state: YonwaState) => state.user);
  const setAuth = useYonwa((state: YonwaState) => state.setAuthOpen);
  const experiences = useYonwa((state: YonwaState) => state.experiences);
  const addBooking = useYonwa((state: YonwaState) => state.addBooking);
  const exp = experiences.find((item) => item.id === id);
  const [name, setName] = useState(user?.displayName ?? "");
  const [phone, setPhone] = useState(user?.phone ?? "");
  const [date, setDate] = useState("");
  const [slot, setSlot] = useState<AvailableSlot | null>(null);
  const [slots, setSlots] = useState<AvailableSlot[]>([]);
  const [participants, setParticipants] = useState(1);
  const [payment, setPayment] = useState<"mobile" | "espèces">("mobile");
  const [loading, setLoading] = useState(false);
  const [slotsLoading, setSlotsLoading] = useState(false);

  useEffect(() => {
    if (!date || !exp) { setSlots([]); setSlot(null); return; }
    setSlotsLoading(true);
    void loadAvailableSlotsDetailed(exp.guideId, date, exp.id).then((available) => { setSlots(available); setSlot(available[0] ?? null); }).finally(() => setSlotsLoading(false));
  }, [date, exp]);

  if (!exp) return <div className="px-6 py-16 text-center"><p className="font-display text-2xl">Expérience introuvable</p><Link to="/explore" className="mt-4 inline-block text-sm text-primary">Explorer</Link></div>;
  if (!user) return <div className="mx-auto max-w-sm px-6 py-20 text-center"><h1 className="font-display text-2xl">Connecte-toi pour réserver</h1><p className="mt-2 text-sm text-muted">Ton compte est partagé avec l'application mobile Flutter.</p><Button className="mt-6" onClick={() => setAuth(true)}>Se connecter</Button></div>;
  const currentUser = user;
  const currentExperience = exp;

  async function submit(event: React.FormEvent) {
    event.preventDefault();
    if (!name.trim() || !phone.trim() || !date || !slot) { toast("Choisis une date et un créneau disponible."); return; }
    setLoading(true);
    try {
      const booking = await createBookingInDb({ experienceId: currentExperience.id, experienceTitle: currentExperience.title, experienceImageUrl: currentExperience.images[0], fullName: name.trim(), phone: phone.trim(), participants, date: `${date}T${slot.startTime}:00`, slot: `${slot.startTime} — ${slot.endTime}`, timeSlotId: slot.id, totalFcfa: currentExperience.priceFcfa * participants, paymentMethod: payment, userId: currentUser.id });
      if (!booking) throw new Error("Supabase non configuré");
      addBooking(booking);
      toast.success("Réservation créée.");
      void navigate({ to: "/booking/$id", params: { id: booking.id } });
    } catch (error) { toast.error(error instanceof Error ? error.message : "Réservation impossible."); } finally { setLoading(false); }
  }

  return <div className="px-4 pt-6 md:px-8"><div className="mx-auto max-w-2xl"><Link to="/experience/$id" params={{ id: exp.id }} className="inline-flex items-center gap-2 text-sm text-muted hover:text-fg"><Hi icon={ArrowLeft01Icon} size={16} />Retour à l'expérience</Link><div className="mt-5 rounded-[28px] bg-surface p-6 shadow-[var(--shadow-border)]"><div className="flex gap-4"><img src={exp.images[0]} alt="" className="size-20 rounded-2xl object-cover" /><div><h1 className="font-display text-2xl font-medium">Réserver</h1><p className="mt-1 text-sm text-muted">{exp.title}</p><p className="mt-2 text-sm font-medium">{formatFcfa(exp.priceFcfa)} / personne</p></div></div><form className="mt-7 space-y-4" onSubmit={submit}><div><Label htmlFor="buy-name">Nom complet</Label><Input id="buy-name" required value={name} onChange={(e) => setName(e.target.value)} /></div><div><Label htmlFor="buy-phone">Téléphone</Label><Input id="buy-phone" required value={phone} onChange={(e) => setPhone(e.target.value)} placeholder="+229 01 00 00 00" /></div><div><Label htmlFor="buy-date">Date</Label><div className="relative"><Hi icon={Calendar03Icon} size={16} className="pointer-events-none absolute top-3.5 left-3 text-muted" /><Input id="buy-date" className="pl-9" type="date" required min={new Date().toISOString().slice(0, 10)} value={date} onChange={(e) => setDate(e.target.value)} /></div></div><div><div className="flex items-center justify-between"><p className="mb-1.5 text-sm font-medium">Créneaux de {exp.guideName}</p>{slotsLoading ? <span className="text-xs text-muted">Chargement...</span> : null}</div>{!date ? <p className="rounded-xl bg-raised p-3 text-sm text-muted">Choisis d'abord une date pour voir les horaires.</p> : slots.length === 0 && !slotsLoading ? <p className="rounded-xl bg-raised p-3 text-sm text-muted">Aucun créneau publié pour cette date. Choisis une autre date.</p> : <div className="grid grid-cols-2 gap-2">{slots.map((value) => <button key={value.id} type="button" onClick={() => setSlot(value)} className={`rounded-xl p-3 text-left text-sm ${slot?.id === value.id ? "bg-fg text-bg" : "bg-raised"}`}><span className="block font-medium">{value.startTime} — {value.endTime}</span><span className="mt-0.5 block text-xs opacity-70">{value.title || "Expérience Yonwa"}</span></button>)}</div>}</div><div className="flex items-center justify-between"><span className="text-sm font-medium">Participants</span><div className="flex items-center gap-3"><button type="button" className="size-9 rounded-full bg-raised" onClick={() => setParticipants((value) => Math.max(1, value - 1))}>−</button><span className="w-6 text-center tabular-nums">{participants}</span><button type="button" className="size-9 rounded-full bg-raised" onClick={() => setParticipants((value) => Math.min(20, value + 1))}>+</button></div></div><div className="grid grid-cols-2 gap-2">{(["mobile", "espèces"] as const).map((value) => <button key={value} type="button" onClick={() => setPayment(value)} className={`h-11 rounded-xl text-sm font-medium ${payment === value ? "bg-fg text-bg" : "bg-raised"}`}>{value === "mobile" ? "Mobile money" : "Espèces"}</button>)}</div><div className="flex items-center justify-between border-t border-border pt-4"><span className="text-sm text-muted">Total</span><span className="font-display text-2xl">{formatFcfa(exp.priceFcfa * participants)}</span></div><Button type="submit" className="w-full" size="lg" disabled={loading || slotsLoading}>{loading ? "Création..." : "Confirmer la réservation"}</Button></form></div></div></div>;
}
