import { useEffect, useMemo, useState } from "react";
import { createFileRoute, Link } from "@tanstack/react-router";
import { ArrowLeft01Icon, Calendar03Icon, Cancel01Icon } from "@/lib/hi";
import { Hi } from "@/lib/icons";
import { createArtisanSlot, deleteArtisanSlot, getSupabaseSession, loadArtisanExperiences, loadArtisanSlots, updateArtisanSlot } from "@/lib/yonwa/supabase";
import type { Experience, TimeSlot } from "@/lib/yonwa/types";
import { Button } from "@/components/ui/button";
import { Input, Label } from "@/components/ui/input";
import { toast } from "sonner";
import { Pencil } from "lucide-react";

export const Route = createFileRoute("/artisan/$id/calendar")({ component: ArtisanCalendarPage });

const WEEKDAYS = ["Lun", "Mar", "Mer", "Jeu", "Ven", "Sam", "Dim"];
const MONTHS = ["Janvier", "Février", "Mars", "Avril", "Mai", "Juin", "Juillet", "Août", "Septembre", "Octobre", "Novembre", "Décembre"];
const iso = (date: Date) => date.toISOString().slice(0, 10);

function applies(slot: TimeSlot, date: Date) {
  const value = iso(date);
  if (!slot.isActive) return false;
  if (slot.recurrence === "once") return slot.slotDate === value;
  if (slot.validFrom && value < slot.validFrom) return false;
  if (slot.validUntil && value > slot.validUntil) return false;
  return slot.recurrence === "daily" || slot.dayOfWeek === date.getDay();
}

function ArtisanCalendarPage() {
  const { id } = Route.useParams();
  const [slots, setSlots] = useState<TimeSlot[]>([]);
  const [experiences, setExperiences] = useState<Experience[]>([]);
  const [month, setMonth] = useState(() => new Date(new Date().getFullYear(), new Date().getMonth(), 1));
  const [selectedDate, setSelectedDate] = useState(() => new Date());
  const [formOpen, setFormOpen] = useState(false);
  const [editingSlot, setEditingSlot] = useState<TimeSlot | null>(null);
  const [mode, setMode] = useState<TimeSlot["recurrence"]>("weekly");
  const [startDate, setStartDate] = useState(iso(new Date()));
  const [endDate, setEndDate] = useState(iso(new Date(Date.now() + 30 * 86400000)));
  const [selectedDays, setSelectedDays] = useState<number[]>([1, 2, 3, 4, 5]);
  const [experienceId, setExperienceId] = useState("");
  const [title, setTitle] = useState("");
  const [startTime, setStartTime] = useState("09:00");
  const [endTime, setEndTime] = useState("11:00");
  const [loading, setLoading] = useState(false);
  const [initialLoading, setInitialLoading] = useState(true);

  useEffect(() => {
    let active = true;
    setInitialLoading(true);
    void Promise.all([loadArtisanSlots(id), loadArtisanExperiences(id)])
      .then(([loadedSlots, loadedExperiences]) => {
        if (!active) return;
        setSlots(loadedSlots);
        setExperiences(loadedExperiences);
      })
      .catch((error: unknown) => {
        if (active) toast.error(error instanceof Error ? error.message : "Impossible de charger l’agenda.");
      })
      .finally(() => { if (active) setInitialLoading(false); });
    return () => { active = false; };
  }, [id]);

  const calendarDays = useMemo(() => {
    const first = new Date(month.getFullYear(), month.getMonth(), 1);
    const leading = (first.getDay() || 7) - 1;
    const total = new Date(month.getFullYear(), month.getMonth() + 1, 0).getDate();
    return [...Array(leading).fill(null), ...Array.from({ length: total }, (_, index) => new Date(month.getFullYear(), month.getMonth(), index + 1))];
  }, [month]);
  const selectedSlots = slots.filter((slot) => applies(slot, selectedDate));

  function toggleDay(day: number) {
    setSelectedDays((current) => current.includes(day) ? current.filter((item) => item !== day) : [...current, day].sort());
  }

  function openCreateForm() {
    setEditingSlot(null);
    setMode("weekly");
    setStartDate(iso(new Date()));
    setEndDate(iso(new Date(Date.now() + 30 * 86400000)));
    setSelectedDays([1, 2, 3, 4, 5]);
    setExperienceId("");
    setTitle("");
    setStartTime("09:00");
    setEndTime("11:00");
    setFormOpen(true);
  }

  function openEditForm(slot: TimeSlot) {
    setEditingSlot(slot);
    setMode(slot.recurrence);
    setStartDate(slot.slotDate ?? slot.validFrom ?? iso(new Date()));
    setEndDate(slot.validUntil ?? iso(new Date(Date.now() + 30 * 86400000)));
    setSelectedDays(slot.dayOfWeek == null ? [] : [slot.dayOfWeek === 0 ? 7 : slot.dayOfWeek]);
    setExperienceId(slot.experienceId ?? "");
    setTitle(slot.title ?? "");
    setStartTime(slot.startTime);
    setEndTime(slot.endTime);
    setFormOpen(true);
  }

  async function submit(event: React.FormEvent) {
    event.preventDefault();
    if (!startTime || !endTime || startTime >= endTime || !startDate || (mode !== "once" && !endDate)) {
      toast.error("Vérifie les dates et les heures du créneau.");
      return;
    }
    if (mode === "weekly" && !selectedDays.length) {
      toast.error("Choisis au moins un jour de la semaine.");
      return;
    }
    if (mode !== "once" && endDate < startDate) {
      toast.error("La fin doit être après le début.");
      return;
    }
    setLoading(true);
    try {
      const session = await getSupabaseSession();
      const authUserId = session?.user.id;
      if (!authUserId) throw new Error("Connecte-toi avant de modifier ton agenda.");
      if (authUserId !== id) throw new Error("Tu ne peux modifier que ton propre agenda.");
      const inputs: Omit<TimeSlot, "id">[] = [];
      const base = { artisanId: id, experienceId: experienceId || undefined, title: title.trim() || undefined, startTime, endTime, isActive: true };
      if (mode === "once") {
        inputs.push({ ...base, recurrence: "once", slotDate: startDate });
      } else if (mode === "daily") {
        inputs.push({ ...base, recurrence: "daily", validFrom: startDate, validUntil: endDate });
      } else {
        selectedDays.forEach((dayOfWeek) => inputs.push({ ...base, recurrence: "weekly", validFrom: startDate, validUntil: endDate, dayOfWeek: dayOfWeek === 7 ? 0 : dayOfWeek }));
      }
      if (editingSlot) {
        const [firstInput, ...additionalInputs] = inputs;
        if (!firstInput) throw new Error("Choisis au moins un jour pour ce créneau.");
        const [updated, ...additional] = await Promise.all([
          updateArtisanSlot(editingSlot.id, firstInput),
          ...additionalInputs.map((input) => createArtisanSlot(input)),
        ]);
        setSlots((current) => [...current.map((slot) => slot.id === updated.id ? updated : slot), ...additional]);
        toast.success("Créneau modifié.");
      } else {
        const created = await Promise.all(inputs.map((input) => createArtisanSlot(input)));
        setSlots((current) => [...current, ...created]);
        toast.success(`${created.length} créneau${created.length > 1 ? "x" : ""} ajouté${created.length > 1 ? "s" : ""}.`);
      }
      setFormOpen(false);
      setEditingSlot(null);
    } catch (error) {
      toast.error(error instanceof Error ? error.message : editingSlot ? "Impossible de modifier ce créneau." : "Impossible de créer les créneaux.");
    } finally {
      setLoading(false);
    }
  }

  async function remove(slot: TimeSlot) {
    try {
      await deleteArtisanSlot(slot.id);
      setSlots((current) => current.filter((item) => item.id !== slot.id));
      toast.success("Créneau supprimé.");
    } catch (error) {
      toast.error(error instanceof Error ? error.message : "Suppression impossible.");
    }
  }

  return (
    <div className="px-4 pt-6 md:px-8">
      <div className="mx-auto max-w-5xl">
        <Link to="/artisan/$id" params={{ id }} className="inline-flex items-center gap-2 text-sm text-muted"><Hi icon={ArrowLeft01Icon} size={16} /> Profil artisan</Link>
        <div className="mt-5 flex flex-wrap items-end justify-between gap-4"><div className="flex items-center gap-3"><span className="inline-flex size-11 items-center justify-center rounded-full bg-primary/10 text-primary"><Hi icon={Calendar03Icon} size={20} /></span><div><h1 className="font-display text-3xl">Mon agenda</h1><p className="text-sm text-muted">Définis quand tes expériences sont disponibles.</p></div></div><Button onClick={openCreateForm}>+ Ajouter des créneaux</Button></div>

        {initialLoading ? (
          <div className="mt-7 grid min-h-64 place-items-center rounded-[28px] bg-surface shadow-[var(--shadow-border)]" role="status" aria-live="polite">
            <div className="flex flex-col items-center gap-3 text-sm text-muted"><span className="size-9 animate-spin rounded-full border-2 border-primary/20 border-t-primary" />Chargement de ton agenda…</div>
          </div>
        ) : <>
        <section className="mt-7 rounded-[28px] bg-surface p-4 shadow-[var(--shadow-border)] md:p-6">
          <div className="flex items-center justify-between"><button type="button" className="inline-flex size-10 items-center justify-center rounded-full bg-raised text-xl" onClick={() => setMonth(new Date(month.getFullYear(), month.getMonth() - 1, 1))} aria-label="Mois précédent">‹</button><div className="text-center"><p className="font-display text-xl font-medium">{MONTHS[month.getMonth()]} {month.getFullYear()}</p><p className="text-xs text-muted">{slots.filter((slot) => slot.validFrom?.slice(0, 7) === iso(month).slice(0, 7) || slot.slotDate?.slice(0, 7) === iso(month).slice(0, 7)).length} règles ce mois</p></div><button type="button" className="inline-flex size-10 items-center justify-center rounded-full bg-raised text-xl" onClick={() => setMonth(new Date(month.getFullYear(), month.getMonth() + 1, 1))} aria-label="Mois suivant">›</button></div>
          <div className="mt-6 grid grid-cols-7 gap-1 text-center text-[11px] font-medium text-muted">{WEEKDAYS.map((day) => <span key={day}>{day}</span>)}</div>
          <div className="mt-2 grid grid-cols-7 gap-1">{calendarDays.map((date, index) => date ? <button key={iso(date)} type="button" onClick={() => setSelectedDate(date)} className={`min-h-14 rounded-xl p-1 text-sm transition-colors md:min-h-20 ${iso(date) === iso(selectedDate) ? "bg-fg text-bg" : "bg-raised hover:bg-border/50"}`}><span className={`mx-auto flex size-7 items-center justify-center rounded-full ${iso(date) === iso(new Date()) && iso(date) !== iso(selectedDate) ? "border border-primary text-primary" : ""}`}>{date.getDate()}</span><span className="mt-1 flex justify-center gap-0.5">{slots.filter((slot) => applies(slot, date)).slice(0, 3).map((slot) => <span key={slot.id} className={`size-1.5 rounded-full ${iso(date) === iso(selectedDate) ? "bg-primary" : "bg-primary"}`} />)}</span></button> : <span key={`empty-${index}`} />)}</div>
        </section>

        <section className="mt-5 rounded-[28px] bg-surface p-5 shadow-[var(--shadow-border)]"><div className="flex items-center justify-between gap-3"><div><h2 className="font-display text-xl font-medium">{selectedDate.toLocaleDateString("fr-FR", { weekday: "long", day: "numeric", month: "long" })}</h2><p className="text-sm text-muted">Créneaux disponibles ce jour</p></div><Button size="sm" variant="outline" onClick={openCreateForm}>Ajouter</Button></div>{selectedSlots.length ? <div className="mt-4 grid gap-2 sm:grid-cols-2">{selectedSlots.map((slot) => <div key={slot.id} className="flex items-center justify-between rounded-2xl bg-raised px-4 py-3"><div><p className="font-medium">{slot.startTime} — {slot.endTime}</p><p className="text-xs text-muted">{slot.title || (slot.experienceId ? experiences.find((experience) => experience.id === slot.experienceId)?.title : "Toutes tes expériences")}</p></div><div className="flex items-center gap-1"><button type="button" className="inline-flex size-9 items-center justify-center rounded-full text-muted hover:bg-border hover:text-fg" onClick={() => openEditForm(slot)} aria-label={`Modifier ${slot.startTime} – ${slot.endTime}`}><Pencil size={16} /></button><button type="button" className="inline-flex size-9 items-center justify-center rounded-full text-danger hover:bg-border" onClick={() => void remove(slot)} aria-label="Supprimer"><Hi icon={Cancel01Icon} size={16} /></button></div></div>)}</div> : <p className="mt-5 rounded-2xl bg-raised p-5 text-center text-sm text-muted">Aucun créneau ce jour. Ajoute une règle quotidienne, hebdomadaire ou ponctuelle.</p>}</section>
        </>}

        {formOpen ? <div className="fixed inset-0 z-50 flex items-end justify-center bg-navy/40 sm:items-center"><div className="max-h-[92dvh] w-full max-w-xl overflow-y-auto rounded-t-[28px] bg-surface p-6 sm:rounded-[28px]"><div className="flex items-start justify-between"><div><h2 className="font-display text-2xl">{editingSlot ? "Modifier le créneau" : "Ajouter des disponibilités"}</h2><p className="mt-1 text-sm text-muted">Une règle peut couvrir plusieurs jours et plusieurs mois.</p></div><button type="button" onClick={() => { setFormOpen(false); setEditingSlot(null); }} aria-label="Fermer" className="inline-flex size-10 items-center justify-center rounded-full bg-raised"><Hi icon={Cancel01Icon} size={18} /></button></div><form onSubmit={submit} className="mt-5 space-y-4"><div><Label htmlFor="slot-experience">Expérience concernée</Label><select id="slot-experience" value={experienceId} onChange={(event) => setExperienceId(event.target.value)} className="h-11 w-full rounded-xl bg-raised px-3 text-sm"><option value="">Toutes mes expériences</option>{experiences.map((experience) => <option key={experience.id} value={experience.id}>{experience.title}</option>)}</select></div><div><Label htmlFor="slot-title">Nom du créneau (facultatif)</Label><Input id="slot-title" value={title} onChange={(event) => setTitle(event.target.value)} placeholder="Matin, visite guidée..." /></div><div><Label>Répétition</Label><div className="mt-2 grid grid-cols-3 gap-2">{(["once", "daily", "weekly"] as const).map((value) => <button key={value} type="button" onClick={() => setMode(value)} className={`h-10 rounded-xl text-sm font-medium ${mode === value ? "bg-fg text-bg" : "bg-raised"}`}>{value === "once" ? "Un jour" : value === "daily" ? "Chaque jour" : "Jours choisis"}</button>)}</div></div><div className="grid gap-3 sm:grid-cols-2"><div><Label htmlFor="slot-start-date">{mode === "once" ? "Date" : "Du"}</Label><Input id="slot-start-date" type="date" value={startDate} onChange={(event) => setStartDate(event.target.value)} required /></div>{mode !== "once" ? <div><Label htmlFor="slot-end-date">Au</Label><Input id="slot-end-date" type="date" value={endDate} onChange={(event) => setEndDate(event.target.value)} required /></div> : null}</div>{mode === "weekly" ? <div><Label>Jours de la semaine</Label><div className="mt-2 grid grid-cols-7 gap-1">{WEEKDAYS.map((day, index) => <button key={day} type="button" onClick={() => toggleDay(index + 1)} className={`rounded-xl py-2 text-xs font-medium ${selectedDays.includes(index + 1) ? "bg-primary text-primary-fg" : "bg-raised text-muted"}`}>{day}</button>)}</div></div> : null}<div className="grid gap-3 sm:grid-cols-2"><div><Label htmlFor="slot-start">Heure de début</Label><Input id="slot-start" type="time" value={startTime} onChange={(event) => setStartTime(event.target.value)} required /></div><div><Label htmlFor="slot-end">Heure de fin</Label><Input id="slot-end" type="time" value={endTime} onChange={(event) => setEndTime(event.target.value)} required /></div></div><Button type="submit" className="w-full" size="lg" disabled={loading}>{loading ? "Enregistrement…" : editingSlot ? "Enregistrer les modifications" : "Enregistrer les disponibilités"}</Button></form></div></div> : null}
      </div>
    </div>
  );
}
