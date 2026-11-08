import { useEffect, useMemo, useState } from "react";
import { ArrowLeft, ArrowRight, Check, CheckCircle2, Flower2, LoaderCircle, Mail, Sparkles, Users } from "lucide-react";
import { publicAnonKey, registerUrl, supabase } from "./lib/supabase";

type PublicSignup = { id: string; first_name: string; last_initial: string; created_at: string };
type Experience = "Découvrir des artisans" | "Trouver des expériences" | "Réserver une prestation" | "Faire connaître mon savoir-faire" | "Autre";
type FormState = { firstName: string; lastName: string; email: string; whatsapp: string; experience: Experience | ""; updates: boolean; website: string };

const initialForm: FormState = { firstName: "", lastName: "", email: "", whatsapp: "", experience: "", updates: true, website: "" };
const experiences: Experience[] = ["Découvrir des artisans", "Trouver des expériences", "Réserver une prestation", "Faire connaître mon savoir-faire", "Autre"];

function useRoute() {
  const [path, setPath] = useState(window.location.pathname);
  useEffect(() => {
    const onPop = () => setPath(window.location.pathname);
    window.addEventListener("popstate", onPop);
    return () => window.removeEventListener("popstate", onPop);
  }, []);
  const navigate = (next: string) => {
    window.history.pushState({}, "", next);
    setPath(next);
    window.scrollTo({ top: 0, behavior: "smooth" });
  };
  return { path, navigate };
}

function BotanicalBackdrop() {
  return <div className="botanical" aria-hidden="true">
    <div className="botanical-glow" />
    <svg className="flower flower-one" viewBox="0 0 360 440" fill="none">
      <g stroke="currentColor" strokeWidth="1.15" opacity=".72">
        <path d="M178 430C183 345 163 274 188 196c15-47 45-78 74-105" />
        <path d="M183 333c-54-53-89-48-116-32 23 40 60 54 116 32Z" />
        <path d="M193 270c45-55 86-62 117-52-19 44-59 64-117 52Z" />
        <path d="M188 196c-5-52-32-84-70-96-8 43 16 79 70 96Z" />
        <path d="M262 91c-26-35-23-62 1-82 28 27 29 54-1 82Z" />
        <path d="M262 91c-45-8-67-30-61-62 37 2 59 23 61 62Z" />
        <path d="M262 91c7-45 31-66 63-58-4 37-25 58-63 58Z" />
        <path d="M262 91c-9 44 8 70 40 76 12-36-2-62-40-76Z" />
        <path d="M262 91c-39 23-48 52-29 78 34-16 45-42 29-78Z" />
        <circle cx="262" cy="91" r="12" />
      </g>
    </svg>
    <svg className="flower flower-two" viewBox="0 0 260 330" fill="none">
      <g stroke="currentColor" strokeWidth="1" opacity=".55">
        <path d="M130 330c-7-82 5-137 30-195" />
        <path d="M131 264c-43-34-73-32-96-14 21 30 52 37 96 14Z" />
        <path d="M151 204c37-42 66-48 91-38-15 34-46 49-91 38Z" />
        <path d="M160 135c-31-5-48-22-45-48 27 2 43 18 45 48Z" />
        <path d="M160 135c5-31 22-48 48-43-3 27-19 42-48 43Z" />
        <path d="M160 135c-27 16-33 36-20 54 23-11 31-29 20-54Z" />
        <circle cx="160" cy="135" r="8" />
      </g>
    </svg>
    <span className="orbit orbit-a" /><span className="orbit orbit-b" />
  </div>;
}

function App() {
  const { path, navigate } = useRoute();
  const [signups, setSignups] = useState<PublicSignup[]>([]);
  const [totalCount, setTotalCount] = useState(0);
  const [loadingList, setLoadingList] = useState(true);
  const [form, setForm] = useState<FormState>(initialForm);
  const [submitting, setSubmitting] = useState(false);
  const [error, setError] = useState("");
  const [success, setSuccess] = useState(false);
  const [emailSent, setEmailSent] = useState(false);
  const isForm = path.startsWith("/inscription");
  const countLabel = useMemo(() => new Intl.NumberFormat("fr-FR").format(totalCount), [totalCount]);

  useEffect(() => {
    if (!supabase) { setLoadingList(false); return; }
    let active = true;
    const load = async () => {
      const { data, count, error: fetchError } = await supabase.from("waitlist_public").select("id,first_name,last_initial,created_at", { count: "exact" }).order("created_at", { ascending: false }).limit(30);
      if (active && !fetchError) { setSignups((data ?? []) as PublicSignup[]); setTotalCount(count ?? data?.length ?? 0); }
      if (active) setLoadingList(false);
    };
    void load();
    const channel = supabase.channel("waitlist-public-feed")
      .on("postgres_changes", { event: "INSERT", schema: "public", table: "waitlist_public" }, (payload) => {
        const row = payload.new as PublicSignup;
        setSignups((current) => [row, ...current.filter((item) => item.id !== row.id)].slice(0, 30));
        setTotalCount((current) => current + 1);
      }).subscribe();
    return () => { active = false; void supabase.removeChannel(channel); };
  }, []);

  const update = <K extends keyof FormState>(key: K, value: FormState[K]) => setForm((current) => ({ ...current, [key]: value }));

  const submit = async (event: React.FormEvent<HTMLFormElement>) => {
    event.preventDefault();
    setError("");
    if (form.website) return;
    if (!registerUrl) { setError("Le formulaire n'est pas encore connecté. Réessayez un peu plus tard."); return; }
    setSubmitting(true);
    try {
      const response = await fetch(registerUrl, {
        method: "POST", headers: { "Content-Type": "application/json", apikey: publicAnonKey, Authorization: `Bearer ${publicAnonKey}` },
        body: JSON.stringify({
          firstName: form.firstName.trim(), lastName: form.lastName.trim(), email: form.email.trim().toLowerCase(),
          whatsapp: form.whatsapp.trim(), experience: form.experience, updates: form.updates, website: form.website
        })
      });
      const result = await response.json().catch(() => ({}));
      if (!response.ok) throw new Error(result.error || "Impossible de finaliser l'inscription. Vérifiez vos informations.");
      setEmailSent(result.emailSent === true);
      setSuccess(true);
      setForm(initialForm);
      navigate("/confirmation");
    } catch (err) {
      setError(err instanceof Error ? err.message : "Une erreur est survenue. Réessayez.");
    } finally { setSubmitting(false); }
  };

  if (path.startsWith("/confirmation") || success) return <main className="page-shell"><BotanicalBackdrop /><section className="success-card">
    <div className="success-icon"><CheckCircle2 size={34} /></div><p className="eyebrow">C'EST LE DÉBUT D'UNE BELLE HISTOIRE</p>
    <h1>Vous êtes sur la liste.</h1><p className="success-copy">Merci de vouloir faire partie des premières personnes à vivre l'expérience Yonwa. Nous avons bien reçu votre inscription.</p>
    <div className="mail-note"><Mail size={18} /><span>{emailSent ? "Un message de confirmation vient d’être envoyé à votre adresse e-mail." : "Votre inscription est enregistrée. L’envoi du message de confirmation n’est pas encore disponible ; nous vous remercions pour votre patience."}</span></div>
    <button className="text-button" onClick={() => navigate("/")}>Retour à l'accueil <ArrowRight size={16} /></button>
  </section></main>;

  return <main className="page-shell">
    <BotanicalBackdrop />
    <header className="topbar"><a className="brand" href="/" onClick={(e) => { e.preventDefault(); navigate("/"); }}><span className="brand-mark"><Flower2 size={20} /></span>yonwa<span className="brand-period">.</span></a><span className="top-note">BIENTÔT, UNE NOUVELLE FAÇON DE VIVRE</span></header>
    {isForm ? <section className="form-layout">
      <button className="back-link" onClick={() => navigate("/")}><ArrowLeft size={16} /> Retour</button>
      <div className="form-heading"><p className="eyebrow">PREMIÈRES EXPÉRIENCES · PREMIERS PRIVILÈGES</p><h1>Faisons connaissance.</h1><p>Inscrivez-vous pour faire partie des premières personnes à découvrir Yonwa dès son lancement.</p></div>
      <form className="signup-form" onSubmit={submit}>
        <div className="form-row"><label>Prénom<input required autoComplete="given-name" value={form.firstName} onChange={(e) => update("firstName", e.target.value)} placeholder="Votre prénom" maxLength={80} /></label><label>Nom<input required autoComplete="family-name" value={form.lastName} onChange={(e) => update("lastName", e.target.value)} placeholder="Votre nom" maxLength={80} /></label></div>
        <label>Adresse e-mail<input required type="email" autoComplete="email" value={form.email} onChange={(e) => update("email", e.target.value)} placeholder="vous@exemple.com" maxLength={254} /></label>
        <label>Numéro WhatsApp <span className="optional">· facultatif</span><input type="tel" autoComplete="tel" value={form.whatsapp} onChange={(e) => update("whatsapp", e.target.value)} placeholder="+229 00 00 00 00" maxLength={30} /></label>
        <label>Quelle expérience souhaitez-vous vivre avec Yonwa ?
          <select required value={form.experience} onChange={(e) => update("experience", e.target.value)}><option value="" disabled>Choisissez une expérience</option>{experiences.map((item) => <option key={item} value={item}>{item}</option>)}</select>
        </label>
        <label className="consent"><input type="checkbox" checked={form.updates} onChange={(e) => update("updates", e.target.checked)} /><span>Je souhaite recevoir les nouvelles et les étapes d'avancement de Yonwa.</span></label>
        <input className="website-trap" tabIndex={-1} autoComplete="off" aria-hidden="true" value={form.website} onChange={(e) => update("website", e.target.value)} />
        {error && <p className="form-error" role="alert">{error}</p>}
        <button className="submit-button" type="submit" disabled={submitting}>{submitting ? <><LoaderCircle className="spin" size={18} /> Inscription en cours…</> : <>Rejoindre la liste d'attente <ArrowRight size={18} /></>}</button>
        <p className="privacy-note">Vos informations restent confidentielles et ne seront utilisées que dans le cadre de Yonwa.</p>
      </form>
    </section> : <section className="hero-layout">
      <div className="hero-copy"><div className="status-pill"><span className="status-dot" /> QUELQUE CHOSE DE BEAU SE PRÉPARE</div>
        <p className="eyebrow hero-eyebrow">L'ART DE VIVRE LES BELLES EXPÉRIENCES</p>
        <h1>Les belles rencontres<br />commencent <em>ici.</em></h1>
        <p className="hero-description">Yonwa se prépare à vous faire découvrir des talents, des savoir-faire et des expériences qui méritent d'être vécues. Soyez parmi les premiers.</p>
        <button className="primary-button" onClick={() => navigate("/inscription")}>S'inscrire dans la file d'attente <ArrowRight size={18} /></button>
        <div className="hero-footnote"><Sparkles size={15} /> Les premières invitations arrivent bientôt.</div>
      </div>
      <aside className="community-card"><div className="community-top"><span className="community-icon"><Users size={18} /></span><span className="live-indicator"><i /> EN DIRECT</span></div>
        <p className="community-label">ILS ONT DÉJÀ REJOINT L'AVENTURE</p><div className="community-count">{loadingList ? "—" : countLabel}<span>+</span></div><p className="community-caption">personnes sur la liste d'attente</p>
        <div className="people-list">{loadingList ? <p className="empty-state">Chargement des inscriptions…</p> : signups.length ? signups.slice(0, 5).map((person) => <div className="person-row" key={person.id}><span className="avatar">{person.first_name.slice(0,1).toUpperCase()}</span><span className="person-name">{person.first_name} {person.last_initial}.</span><span className="joined"><Check size={13} /> Inscrit</span></div>) : <p className="empty-state">La première place n'attend que vous.</p>}</div>
        <div className="community-bottom"><span className="pulse" /> La communauté grandit doucement.</div>
      </aside>
    </section>}
    <footer className="footer"><span>© {new Date().getFullYear()} YONWA</span><span>FAIT AVEC <span className="heart">♥</span> POUR LES BELLES EXPÉRIENCES</span><a href="mailto:contact@yonwa.com">Nous contacter</a></footer>
  </main>;
}
export default App;