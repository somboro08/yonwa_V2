import { createFileRoute, Link } from "@tanstack/react-router";
import { useEffect, useMemo, useState, type ChangeEvent } from "react";
import { ArrowLeft01Icon, Camera01Icon } from "@/lib/hi";
import { Hi } from "@/lib/icons";
import { Button } from "@/components/ui/button";
import { Input, Label } from "@/components/ui/input";
import { useYonwa, type YonwaState } from "@/lib/yonwa/store";
import { getSupabase } from "@/lib/yonwa/supabase";
import { getMyArtisanApplication, saveMyArtisanDraft, uploadArtisanFile, type ArtisanApplication } from "@/lib/yonwa/artisan";
import { toast } from "sonner";

export const Route = createFileRoute("/artisan-application" as any)({ component: ArtisanApplicationPage });

const steps = [
  { title: "Ton activité", description: "Présente ce que tu veux faire découvrir.", fields: ["activity_name", "activity_type", "activity_description", "activity_years"] },
  { title: "Le responsable", description: "Ces informations permettent à l’équipe de te joindre.", fields: ["manager_full_name", "manager_role", "manager_phone", "manager_email"] },
  { title: "Adresse et lieu", description: "Indique où l’activité est organisée.", fields: ["business_address", "city", "district", "activity_location", "latitude", "longitude"] },
  { title: "L’offre et les tarifs", description: "Décris les conditions auxquelles les voyageurs participeront.", fields: ["unit_price_fcfa", "unit_label", "duration", "group_size", "audience"] },
  { title: "Photos et identité", description: "Ajoute des preuves visuelles de ton activité et une pièce du responsable.", fields: [] },
] as const;

const labels: Record<string, string> = {
  activity_name: "Nom de l’activité", activity_type: "Type d’activité", activity_description: "Description détaillée (40 caractères minimum)", activity_years: "Années d’expérience",
  manager_full_name: "Nom complet du responsable", manager_role: "Fonction", manager_phone: "Téléphone", manager_email: "Adresse e-mail",
  business_address: "Adresse professionnelle", city: "Ville", district: "Quartier ou commune", activity_location: "Lieu précis de l’expérience", latitude: "Latitude (facultatif)", longitude: "Longitude (facultatif)",
  unit_price_fcfa: "Prix en FCFA par unité", unit_label: "Unité facturée", duration: "Durée", group_size: "Capacité ou taille du groupe", audience: "Public visé et conditions particulières",
};

function ArtisanApplicationPage() {
  const user = useYonwa((s: YonwaState) => s.user);
  const setAuthOpen = useYonwa((s: YonwaState) => s.setAuthOpen);
  const sb = useMemo(() => getSupabase(), []);
  const [application, setApplication] = useState<ArtisanApplication | null>(null);
  const [values, setValues] = useState<Record<string, string>>({});
  const [mediaPaths, setMediaPaths] = useState<string[]>([]);
  const [identityPath, setIdentityPath] = useState<string | null>(null);
  const [step, setStep] = useState(0);
  const [loading, setLoading] = useState(true);
  const [saving, setSaving] = useState(false);
  const [uploading, setUploading] = useState(false);
  const [error, setError] = useState("");

  useEffect(() => {
    if (!user || !sb) { setLoading(false); return; }
    void getMyArtisanApplication().then(async (existing) => {
      let row = existing;
      if (!row) {
        const { data, error: insertError } = await sb.from("artisan_applications").insert({ user_id: user.id }).select().single();
        if (insertError) throw insertError;
        row = data as ArtisanApplication;
      }
      const initial: Record<string, string> = {};
      for (const stepConfig of steps) for (const field of stepConfig.fields) initial[field] = row?.[field] == null ? "" : String(row[field]);
      setApplication(row);
      setValues(initial);
      setMediaPaths(Array.isArray(row.media_paths) ? row.media_paths as string[] : []);
      setIdentityPath(typeof row.identity_document_path === "string" ? row.identity_document_path : null);
      setStep(Math.max(0, Math.min(4, Number(row.current_step ?? 1) - 1)));
    }).catch((loadError) => setError(loadError instanceof Error ? loadError.message : "Impossible de charger le dossier."))
      .finally(() => setLoading(false));
  }, [user, sb]);

  async function save(nextStep = step, submit = false) {
    if (!sb || !user) return;
    setSaving(true); setError("");
    try {
      const payload: Record<string, unknown> = { ...values, current_step: submit ? 6 : nextStep + 1, media_paths: mediaPaths, identity_document_path: identityPath };
      if (submit) { payload.status = "pending_review"; payload.submitted_at = new Date().toISOString(); }
      const row = await saveMyArtisanDraft(sb, user.id, payload);
      setApplication(row);
      setStep(nextStep);
      if (submit) toast.success("Ton dossier a été transmis à l’équipe Yonwa.");
    } catch (saveError) {
      const detail = saveError instanceof Error ? saveError.message : "Erreur lors de l’enregistrement.";
      setError(detail.includes("Complète les informations") ? "Il manque des informations obligatoires. Vérifie ton identité, le lieu, le prix et les médias." : detail);
    } finally { setSaving(false); }
  }

  async function uploadFiles(event: ChangeEvent<HTMLInputElement>, kind: "identity" | "photo" | "video") {
    if (!sb || !user || !application) return;
    const selected = Array.from(event.currentTarget.files ?? []);
    event.currentTarget.value = "";
    if (!selected.length) return;
    setUploading(true); setError("");
    try {
      const accepted = kind === "identity" ? selected.slice(0, 1) : selected.slice(0, kind === "photo" ? Math.max(0, 5 - mediaPaths.length) : 1);
      const uploaded: string[] = [];
      for (const file of accepted) uploaded.push(await uploadArtisanFile(sb, user.id, application.id, file, kind));
      if (kind === "identity") setIdentityPath(uploaded[0] ?? identityPath);
      else setMediaPaths((current) => [...current, ...uploaded]);
      const paths = kind === "identity" ? mediaPaths : [...mediaPaths, ...uploaded];
      await saveMyArtisanDraft(sb, user.id, { ...values, current_step: step + 1, media_paths: paths, identity_document_path: kind === "identity" ? uploaded[0] : identityPath });
      toast.success(kind === "identity" ? "Pièce d’identité ajoutée." : "Média ajouté au dossier.");
    } catch (uploadError) { setError(uploadError instanceof Error ? uploadError.message : "Échec de l’envoi du fichier."); }
    finally { setUploading(false); }
  }

  if (!user) return <div className="mx-auto max-w-lg px-5 py-16 text-center"><h1 className="font-display text-2xl">Connecte-toi pour préparer ta candidature</h1><Button className="mt-5" onClick={() => setAuthOpen(true)}>Se connecter</Button></div>;
  if (loading) return <div className="mx-auto max-w-2xl px-5 py-12 text-sm text-muted">Chargement de ton dossier…</div>;
  if (error && !application) return <div className="mx-auto max-w-xl px-5 py-12"><p className="text-sm text-red-700">{error}</p></div>;
  if (!application) return null;
  if (application.status !== "draft") return <ApplicationTracking application={application} />;

  const current = steps[step];
  return <div className="mx-auto max-w-2xl px-4 py-6 md:px-8 md:py-10">
    <Link to="/profile" className="inline-flex items-center gap-2 text-sm text-muted hover:text-fg"><Hi icon={ArrowLeft01Icon} size={16}/>Mon profil</Link>
    <div className="mt-5 rounded-[28px] bg-surface p-5 shadow-[var(--shadow-border)] sm:p-8">
      <div className="flex gap-1.5" aria-label={`Étape ${step + 1} sur 5`}>{steps.map((item, index) => <span key={item.title} className={`h-1.5 flex-1 rounded-full ${index <= step ? "bg-primary" : "bg-border"}`} />)}</div>
      <p className="mt-6 text-xs font-semibold uppercase tracking-[.14em] text-primary">Dossier artisan · étape {step + 1}/5</p>
      <h1 className="mt-2 font-display text-3xl font-medium">{current.title}</h1>
      <p className="mt-2 text-sm text-muted">{current.description} Tes réponses sont sauvegardées à chaque étape.</p>
      <div className="mt-6 space-y-4">
        {current.fields.map((field) => <div key={field}><Label htmlFor={field}>{labels[field]}</Label>{field === "activity_description" || field === "business_address" || field === "activity_location" || field === "audience" ? <textarea id={field} value={values[field] ?? ""} onChange={(e) => setValues((v) => ({ ...v, [field]: e.target.value }))} rows={field === "activity_description" ? 5 : 3} className="mt-1.5 w-full rounded-xl border border-border bg-bg px-3.5 py-3 text-sm outline-none focus:ring-2 focus:ring-primary/30" /> : <Input id={field} type={["activity_years","latitude","longitude","unit_price_fcfa"].includes(field) ? "number" : field === "manager_email" ? "email" : "text"} min={field === "unit_price_fcfa" ? 1 : undefined} value={values[field] ?? ""} onChange={(e) => setValues((v) => ({ ...v, [field]: e.target.value }))} className="mt-1.5" />}</div>)}
        {step === 4 ? <>
          <div className="rounded-2xl border border-border p-4"><p className="font-medium">Images et vidéo de l’activité</p><p className="mt-1 text-xs text-muted">Ajoute jusqu’à cinq photos et une courte vidéo de présentation.</p><div className="mt-4 flex flex-wrap gap-2"><label className="inline-flex h-10 cursor-pointer items-center gap-2 rounded-xl bg-raised px-4 text-sm"><Hi icon={Camera01Icon} size={16}/>Photos<input type="file" accept="image/png,image/jpeg,image/webp" multiple className="sr-only" onChange={(e) => void uploadFiles(e,"photo" )}/></label><label className="inline-flex h-10 cursor-pointer items-center gap-2 rounded-xl bg-raised px-4 text-sm"><Hi icon={Camera01Icon} size={16}/>Vidéo<input type="file" accept="video/mp4,video/quicktime" className="sr-only" onChange={(e) => void uploadFiles(e,"video")}/></label></div><p className="mt-3 text-xs text-muted">{mediaPaths.length} média(s) enregistré(s) {uploading ? "· envoi en cours…" : ""}</p></div>
          <div className="rounded-2xl border border-border p-4"><p className="font-medium">Pièce d’identité du responsable</p><p className="mt-1 text-xs text-muted">Fichier privé visible uniquement par le candidat et les administrateurs.</p><label className="mt-4 inline-flex h-10 cursor-pointer items-center gap-2 rounded-xl bg-raised px-4 text-sm"><Hi icon={Camera01Icon} size={16}/><span>{identityPath ? "Document ajouté · remplacer" : "Ajouter une pièce d’identité"}</span><input type="file" accept="image/png,image/jpeg,application/pdf" className="sr-only" onChange={(e) => void uploadFiles(e,"identity")}/></label></div>
        </> : null}
      </div>
      {error ? <p role="alert" className="mt-4 rounded-xl bg-red-50 p-3 text-sm text-red-700">{error}</p> : null}
      <div className="mt-7 flex gap-3">{step > 0 ? <Button variant="outline" onClick={() => void save(step - 1)} disabled={saving || uploading}>Retour</Button> : null}<Button className="flex-1" disabled={saving || uploading} onClick={() => void (step < 4 ? save(step + 1) : save(step, true))}>{saving ? "Enregistrement…" : step < 4 ? "Enregistrer et continuer" : "Envoyer mon dossier"}</Button></div>
    </div>
  </div>;
}

function ApplicationTracking({ application }: { application: ArtisanApplication }) {
  const labels: Record<string, string> = { pending_review: "Dossier transmis", on_hold: "Dossier en attente", approved: "Candidature validée", rejected: "Candidature refusée" };
  const description: Record<string, string> = { pending_review: "L’équipe Yonwa analyse ton activité dans les prochaines heures et te répondra dans l’application.", on_hold: "L’équipe a mis le dossier en attente. Tu peux consulter son message ici.", approved: "Ton compte est maintenant activé comme artisan. Les outils de publication et de gestion sont disponibles dans ton profil.", rejected: "Consulte le retour personnalisé de l’équipe Yonwa ci-dessous." };
  return <div className="mx-auto max-w-2xl px-4 py-8 md:px-8"><Link to="/profile" className="text-sm text-muted">← Mon profil</Link><div className="mt-5 rounded-[28px] bg-surface p-6 shadow-[var(--shadow-border)] sm:p-8"><p className="text-xs font-semibold uppercase tracking-[.14em] text-primary">Suivi de candidature</p><h1 className="mt-2 font-display text-3xl font-medium">{labels[application.status] ?? "Candidature"}</h1><p className="mt-3 text-sm leading-6 text-muted">{description[application.status] ?? "Ton dossier est enregistré."}</p>{typeof application.admin_message === "string" && application.admin_message ? <div className="mt-6 rounded-2xl bg-raised p-4"><p className="text-xs font-semibold uppercase tracking-wide text-muted">Message de l’équipe Yonwa</p><p className="mt-2 whitespace-pre-wrap text-sm">{application.admin_message}</p></div> : null}<div className="mt-6 grid grid-cols-2 gap-3 text-sm">{[["Activité", application.activity_name], ["Responsable", application.manager_full_name], ["Ville", application.city], ["Prix unitaire", application.unit_price_fcfa ? `${application.unit_price_fcfa} FCFA / ${application.unit_label}` : ""]].filter((entry) => entry[1]).map(([label, value]) => <div key={String(label)} className="rounded-xl border border-border p-3"><p className="text-xs text-muted">{String(label)}</p><p className="mt-1 font-medium">{String(value)}</p></div>)}</div></div></div>;
}
