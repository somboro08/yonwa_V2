import { useEffect, useRef, useState, type ReactNode } from "react";
import { Link, useNavigate } from "@tanstack/react-router";
import {
  AiChat01Icon,
  ArrowLeft01Icon,
  ArrowRight01Icon,
  Cancel01Icon,
  SentIcon,
} from "@/lib/hi";
import { Hi } from "@/lib/icons";
import { Button } from "@/components/ui/button";
import { Input, Label } from "@/components/ui/input";
import { useYonwa, type YonwaState } from "@/lib/yonwa/store";
import { askGrio } from "@/lib/yonwa/grio";
import { ExperienceRow } from "@/components/experience-card";
import { ChatMarkdown } from "@/components/chat-markdown";
import { cn } from "@/lib/utils";
import { Mic, Copy, ThumbsUp, ThumbsDown, MoreHorizontal, CheckCheck, Sparkles } from "lucide-react";

import { getLocalUser, getSupabaseSession, googleAuthTarget, isSupabaseConfigured, signInSupabase, signInWithGoogleSupabase, signUpSupabase } from "@/lib/yonwa/supabase";
import { toast } from "sonner";

export function AuthSheet() {
  const open = useYonwa((s: YonwaState) => s.authOpen);
  const setOpen = useYonwa((s: YonwaState) => s.setAuthOpen);
  const signIn = useYonwa((s: YonwaState) => s.signIn);
  const hydrateAccount = useYonwa((s: YonwaState) => s.hydrateAccount);
  const user = useYonwa((s: YonwaState) => s.user);
  const navigate = useNavigate();
  const [mode, setMode] = useState<"in" | "up">("in");
  const [name, setName] = useState("");
  const [email, setEmail] = useState("");
  const [password, setPassword] = useState("");
  const [phone, setPhone] = useState("");
  const [loading, setLoading] = useState(false);
  const [googleLoading, setGoogleLoading] = useState(false);

  // Filet de sécurité universel : quel que soit le chemin de connexion
  // (Google, email, adoption de session par app-frame), le layer se ferme
  // dès qu'un utilisateur est hydraté.
  useEffect(() => {
    if (user && open) setOpen(false);
  }, [user, open, setOpen]);

  if (!open) return null;

  async function handleSubmit(e: React.FormEvent) {
    e.preventDefault();
    if (!email.trim()) return;
    setLoading(true);
    try {
      if (!isSupabaseConfigured()) {
        signIn({ displayName: name.trim() || email.split("@")[0], email: email.trim(), phone: phone.trim(), isArtisan: false });
        toast.success("Mode local : ajoute les clés Supabase pour synchroniser ton compte.");
        return;
      }
      const authUser = mode === "up"
        ? await signUpSupabase(email.trim(), password.trim(), name.trim(), phone.trim())
        : await signInSupabase(email.trim(), password.trim());
      const session = await getSupabaseSession();
      if (!session?.user) {
        toast.success("Compte créé. Vérifie ton email puis connecte-toi.");
        setMode("in");
        return;
      }
      const localUser = await getLocalUser(authUser ?? session.user);
      await hydrateAccount(localUser);
      setOpen(false);
      toast.success(mode === "up" ? "Compte créé avec succès !" : "Bienvenue de retour sur Yonwa !");
    } catch (error) {
      toast.error(error instanceof Error ? error.message : "Connexion impossible. Vérifie tes identifiants.");
    } finally {
      setLoading(false);
    }
  }

  async function handleGoogle() {
    if (!isSupabaseConfigured()) {
      toast.error("Supabase n'est pas configuré pour Google.");
      return;
    }
    const popup = window.open("about:blank", "yonwa-google-auth", "popup,width=520,height=720");
    if (!popup) {
      toast.error("Autorise les fenêtres popup pour choisir ton compte Google.");
      return;
    }
    setGoogleLoading(true);
    const target = googleAuthTarget();
    let settled = false;
    let pollTimer: number | undefined;
    let timeoutTimer: number | undefined;

    function cleanup() {
      if (pollTimer !== undefined) window.clearInterval(pollTimer);
      if (timeoutTimer !== undefined) window.clearTimeout(timeoutTimer);
      window.removeEventListener("storage", onStorage);
    }

    function finish(session: NonNullable<Awaited<ReturnType<typeof getSupabaseSession>>>) {
      if (settled) return;
      settled = true;
      cleanup();
      // Le layer se ferme immédiatement : même si le profil ne se charge pas,
      // l'utilisateur est authentifié et n'a plus besoin du formulaire ouvert.
      setOpen(false);
      void (async () => {
        try {
          await hydrateAccount(await getLocalUser(session.user));
          toast.success("Bienvenue sur Yonwa !");
        } catch (error) {
          toast.error(error instanceof Error ? error.message : "La session Google n'a pas pu être chargée.");
        }
        // Toute la suite a lieu dans cet onglet : la fenêtre de connexion ne
        // fait que se refermer. Si l'onglet n'est pas déjà à l'accueil, on y
        // fait ici la redirection que le popup aurait faite.
        if (window.location.pathname !== "/") void navigate({ to: "/" });
      })();
    }

    function checkSession() {
      if (settled) return;
      void getSupabaseSession()
        .then((session) => {
          if (!settled && session?.user) finish(session);
        })
        .catch(() => { /* poll suivant */ });
    }

    // Google coupe window.opener (COOP) pendant la sélection du compte : le
    // callback du popup ne peut donc ni poster de message ni se refermer sur
    // nous (chaque appel cross-fenêtre est bloqué ET journalisé en erreur).
    // On travaille uniquement sur le stockage : le callback y écrit la session
    // (même origine en prod/dev localhost, pont ré-atterri en IP locale) et ce
    // polling la voit apparaître — il n'y a aucun appel vers le popup.
    // L'événement `storage` émis par le popup rend la détection quasi
    // instantanée quand les deux fenêtres partagent l'origine.
    const onStorage = (event: StorageEvent) => {
      if (settled) return;
      if (event.key && !event.key.includes("auth-token")) return;
      checkSession();
    };
    window.addEventListener("storage", onStorage);
    pollTimer = window.setInterval(checkSession, 1000);
    timeoutTimer = window.setTimeout(() => {
      if (settled) return;
      settled = true;
      cleanup();
      toast.error("La connexion Google n'a pas abouti. Réessaie.");
    }, 90000);

    try {
      const url = await signInWithGoogleSupabase(target.redirectTo);
      popup.location.href = url;
    } catch (error) {
      cleanup();
      // Jamais passé par Google : la référence du popup est encore locale.
      popup.close();
      toast.error(error instanceof Error ? error.message : "Connexion Google impossible.");
    } finally {
      setGoogleLoading(false);
    }
  }

  return (
    <div className="fixed inset-0 z-50 flex items-end justify-center sm:items-center">
      <button
        type="button"
        className="absolute inset-0 bg-navy/40"
        aria-label="Fermer"
        onClick={() => setOpen(false)}
      />
      <div className="relative w-full max-w-md rounded-t-[28px] bg-surface p-6 shadow-[var(--shadow-border)] sm:rounded-[28px]">
        <div className="mx-auto mb-4 h-1 w-10 rounded-full bg-border sm:hidden" />
        <h2 className="font-display text-2xl font-medium">
          {mode === "up" ? "Créer un compte" : "Se connecter"}
        </h2>
        <p className="mt-1 text-sm text-muted">
          Connecte-toi pour réserver tes immersions et retrouver tes tickets QR.
        </p>
        <form className="mt-5 space-y-3" onSubmit={handleSubmit}>
          {mode === "up" ? (
            <div>
              <Label htmlFor="nm">Nom complet</Label>
              <Input
                id="nm"
                value={name}
                onChange={(e) => setName(e.target.value)}
                placeholder="Adjovi Kponou"
              />
            </div>
          ) : null}
          <div>
            <Label htmlFor="em">Adresse Email</Label>
            <Input
              id="em"
              type="email"
              required
              value={email}
              onChange={(e) => setEmail(e.target.value)}
              placeholder="toi@yonwa.bj"
            />
          </div>
          <div>
            <Label htmlFor="pw">Mot de passe</Label>
            <Input
              id="pw"
              type="password"
              value={password}
              onChange={(e) => setPassword(e.target.value)}
              placeholder="••••••••"
            />
          </div>
          <div>
            <Label htmlFor="ph">Téléphone</Label>
            <Input
              id="ph"
              value={phone}
              onChange={(e) => setPhone(e.target.value)}
              placeholder="+229 01 00 00 00"
            />
          </div>
          <Button type="submit" className="mt-2 w-full" size="lg" disabled={loading}>
            {loading ? "Connexion en cours..." : mode === "up" ? "Créer mon compte" : "Se connecter"}
          </Button>
        </form>
        <div className="my-4 flex items-center gap-3 text-xs text-faint"><span className="h-px flex-1 bg-border" /><span>ou</span><span className="h-px flex-1 bg-border" /></div>
        <Button type="button" variant="outline" className="w-full" size="lg" disabled={loading || googleLoading} onClick={() => void handleGoogle()}>
          {googleLoading ? "Ouverture de Google..." : "Continuer avec Google"}
        </Button>
        <button
          type="button"
          className="mt-4 w-full text-center text-sm text-muted hover:underline"
          onClick={() => setMode(mode === "up" ? "in" : "up")}
        >
          {mode === "up"
            ? "Déjà un compte ? Se connecter"
            : "Pas encore de compte ? Créer un compte"}
        </button>
      </div>
    </div>
  );
}

const SUGGESTIONS = [
  "Une journée à Ouidah",
  "Cuisine locale à Cotonou",
  "Quelque chose sur l’eau",
  "Artisanat à offrir",
];

export function AssistantSheet() {
  const open = useYonwa((s: YonwaState) => s.assistantOpen);
  const setOpen = useYonwa((s: YonwaState) => s.setAssistantOpen);
  const chat = useYonwa((s: YonwaState) => s.chat);
  const experiences = useYonwa((s: YonwaState) => s.experiences);
  const user = useYonwa((s: YonwaState) => s.user);
  const push = useYonwa((s: YonwaState) => s.pushChat);
  const [draft, setDraft] = useState("");
  const [busy, setBusy] = useState(false);
  const bottomRef = useRef<HTMLDivElement | null>(null);

  useEffect(() => {
    bottomRef.current?.scrollIntoView({ behavior: "smooth" });
  }, [chat, busy]);

  async function send(text: string) {
    const msg = text.trim();
    if (!msg || busy) return;
    setDraft("");
    await push({ role: "user", content: msg, experienceIds: [] });
    setBusy(true);
    try {
      const res = await askGrio({ data: { message: msg, catalog: experiences, history: chat, user } });
      await push({ role: "assistant", content: res.message, experienceIds: res.experienceIds });
    } catch (error) {
      const message = error instanceof Error ? error.message : "Le service Griot n'a pas pu traiter la demande. Réessaie.";
      push({ role: "assistant", content: message, experienceIds: [] });
    } finally {
      setBusy(false);
    }
  }

  if (!open) return null;

  return (
    <>
      {/* ── DESKTOP : panneau latéral (sm et plus) ── */}
      <div className="fixed inset-0 z-50 hidden sm:flex sm:justify-end">
        <button type="button" className="absolute inset-0 bg-navy/40" aria-label="Fermer" onClick={() => setOpen(false)} />
        <aside className="relative flex h-full w-full max-w-md flex-col bg-bg shadow-[var(--shadow-border)]">
          <header className="flex items-center gap-3 border-b border-border px-4 py-3">
            <span className="inline-flex size-10 items-center justify-center rounded-full bg-primary text-primary-fg">
              <Hi icon={AiChat01Icon} size={18} />
            </span>
            <div className="min-w-0 flex-1">
              <p className="font-display text-lg font-medium">Grio</p>
              <p className="text-xs text-muted">Assistant Yonwa</p>
            </div>
            <button type="button" className="inline-flex size-10 items-center justify-center rounded-full hover:bg-raised" onClick={() => setOpen(false)} aria-label="Fermer">
              <Hi icon={Cancel01Icon} size={18} />
            </button>
          </header>
          <div className="flex-1 space-y-4 overflow-y-auto px-4 py-4">
            {chat.length === 0 ? (
              <div className="pt-6">
                <p className="font-display text-2xl font-medium">Où veux-tu aller ?</p>
                <p className="mt-2 text-sm text-muted">Une ville, une envie, un rythme. Grio lit le catalogue Yonwa.</p>
                <div className="mt-5 flex flex-wrap gap-2">
                  {SUGGESTIONS.map((s) => (
                    <button key={s} type="button" onClick={() => send(s)} className="rounded-full bg-surface px-3.5 py-2 text-sm shadow-[var(--shadow-border)]">{s}</button>
                  ))}
                </div>
              </div>
            ) : (
              chat.map((m) => (
                <div key={m.id} className={cn("max-w-[92%]", m.role === "user" ? "ml-auto" : "")}>
                  <div className={cn("rounded-2xl px-3.5 py-2.5 text-sm", m.role === "user" ? "rounded-br-md bg-fg text-bg" : "rounded-bl-md bg-surface shadow-[var(--shadow-border)]")}>
                    {m.role === "assistant" ? <ChatMarkdown content={m.content} /> : m.content}
                  </div>
                  {m.experienceIds.length ? (
                    <div className="mt-2 space-y-1">
                      {m.experienceIds.map((id: string) => { const exp = experiences.find((e) => e.id === id); return exp ? <ExperienceRow key={id} experience={exp} /> : null; })}
                    </div>
                  ) : null}
                </div>
              ))
            )}
            {busy && <p className="text-sm text-muted">Grio cherche dans le catalogue…</p>}
            <div ref={bottomRef} />
          </div>
          <form className="border-t border-border p-3" onSubmit={(e) => { e.preventDefault(); void send(draft); }}>
            <div className="flex items-center gap-2 rounded-full bg-surface pr-1.5 shadow-[var(--shadow-border)]">
              <input value={draft} onChange={(e) => setDraft(e.target.value)} placeholder="Écris à Grio…" className="h-12 flex-1 bg-transparent px-4 text-sm outline-none placeholder:text-faint" />
              <button type="submit" disabled={busy} className="inline-flex size-10 items-center justify-center rounded-full bg-primary text-primary-fg" aria-label="Envoyer">
                <Hi icon={SentIcon} size={16} />
              </button>
            </div>
          </form>
        </aside>
      </div>

      {/* ── MOBILE : plein écran immersif (< sm) ── */}
      <div
        className="fixed inset-0 z-50 flex flex-col sm:hidden"
        style={{ background: "linear-gradient(160deg, #0b1220 0%, #111a2e 55%, #1a1030 100%)" }}
      >
        {/* Header mobile */}
        <header className="relative flex items-center gap-3 px-4 pt-12 pb-4">
          <button type="button" className="inline-flex size-10 items-center justify-center rounded-full text-white/70 hover:bg-white/10" onClick={() => setOpen(false)} aria-label="Fermer">
            <Hi icon={ArrowLeft01Icon} size={20} />
          </button>
          {/* Orbe avatar animée */}
          <div className="relative">
            <div className="size-11 rounded-full flex items-center justify-center"
              style={{ background: "linear-gradient(135deg, #ef8e0e 0%, #f3c565 50%, #e85d75 100%)", boxShadow: "0 0 20px rgba(239,142,14,0.5)" }}>
              <Sparkles className="size-5 text-white" />
            </div>
            <span className="absolute -right-0.5 -bottom-0.5 size-3 rounded-full border-2" style={{ background: "#2e9e5b", borderColor: "#0b1220" }} />
          </div>
          <div className="flex-1 min-w-0">
            <p className="font-display text-lg font-semibold text-white leading-tight">Grio</p>
            <p className="text-xs text-white/50 leading-tight">Assistant IA · Yonwa</p>
          </div>
          <button type="button" className="inline-flex size-10 items-center justify-center rounded-full text-white/70 hover:bg-white/10" aria-label="Options">
            <MoreHorizontal className="size-5" />
          </button>
        </header>

        {/* Zone messages */}
        <div className="flex-1 overflow-y-auto px-4 py-2 space-y-4">
          {chat.length === 0 ? (
            /* État vide */
            <div className="flex flex-col items-center justify-center min-h-full pb-8 text-center">
              <div className="size-28 rounded-full flex items-center justify-center mb-6"
                style={{ background: "radial-gradient(circle at 35% 35%, #f3c565, #ef8e0e 40%, #e85d75 80%, #1a1030)", boxShadow: "0 0 60px rgba(239,142,14,0.35), 0 0 120px rgba(239,142,14,0.15)" }}>
                <Sparkles className="size-12 text-white" style={{ filter: "drop-shadow(0 2px 8px rgba(255,255,255,0.5))" }} />
              </div>
              <h2 className="font-display text-3xl font-semibold text-white leading-tight">
                Où veux-tu<br /><span style={{ color: "#f3c565" }}>aller ?</span>
              </h2>
              <p className="mt-3 text-sm text-white/50 max-w-xs leading-relaxed">
                Une ville, une envie, un rythme.<br />Grio lit le catalogue Yonwa pour toi.
              </p>
              <div className="mt-8 flex flex-col gap-2.5 w-full max-w-xs">
                {SUGGESTIONS.map((s) => (
                  <button key={s} type="button" onClick={() => send(s)}
                    className="flex items-center gap-3 rounded-2xl px-4 py-3.5 text-sm text-left transition-all active:scale-95"
                    style={{ background: "rgba(255,255,255,0.06)", border: "1px solid rgba(255,255,255,0.10)", color: "rgba(255,255,255,0.85)" }}>
                    <span className="size-7 rounded-xl flex items-center justify-center shrink-0" style={{ background: "rgba(239,142,14,0.2)" }}>
                      <Sparkles className="size-3.5" style={{ color: "#f3c565" }} />
                    </span>
                    {s}
                  </button>
                ))}
              </div>
            </div>
          ) : (
            <>
              {chat.map((m) => (
                <div key={m.id} className={cn("flex gap-2.5 max-w-[88%]", m.role === "user" ? "ml-auto flex-row-reverse" : "")}>
                  {m.role === "assistant" && (
                    <div className="size-8 rounded-full flex items-center justify-center shrink-0 mt-auto"
                      style={{ background: "linear-gradient(135deg, #ef8e0e, #f3c565)", boxShadow: "0 0 10px rgba(239,142,14,0.4)" }}>
                      <Sparkles className="size-3.5 text-white" />
                    </div>
                  )}
                  <div>
                    <div className={cn("rounded-2xl px-4 py-3 text-sm leading-relaxed",
                      m.role === "user" ? "rounded-br-md text-white" : "rounded-bl-md text-white/90")}
                      style={m.role === "user"
                        ? { background: "linear-gradient(135deg, #ef8e0e, #f3a020)" }
                        : { background: "rgba(255,255,255,0.08)", border: "1px solid rgba(255,255,255,0.10)" }}>
                      {m.role === "assistant" ? <ChatMarkdown content={m.content} /> : m.content}
                    </div>
                    {m.experienceIds.length > 0 && (
                      <div className="mt-2 space-y-2">
                        {m.experienceIds.map((id: string) => { const exp = experiences.find((e) => e.id === id); return exp ? <ExperienceRow key={id} experience={exp} /> : null; })}
                      </div>
                    )}
                    {m.role === "assistant" && (
                      <div className="mt-1.5 flex items-center gap-1 px-1">
                        <button type="button" className="p-1.5 rounded-lg text-white/40 hover:text-white/70 transition-colors"><Copy className="size-3.5" /></button>
                        <button type="button" className="p-1.5 rounded-lg text-white/40 hover:text-white/70 transition-colors"><ThumbsUp className="size-3.5" /></button>
                        <button type="button" className="p-1.5 rounded-lg text-white/40 hover:text-white/70 transition-colors"><ThumbsDown className="size-3.5" /></button>
                      </div>
                    )}
                  </div>
                </div>
              ))}
              {/* Indicateur de frappe */}
              {busy && (
                <div className="flex gap-2.5 max-w-[88%]">
                  <div className="size-8 rounded-full flex items-center justify-center shrink-0"
                    style={{ background: "linear-gradient(135deg, #ef8e0e, #f3c565)" }}>
                    <Sparkles className="size-3.5 text-white" />
                  </div>
                  <div className="rounded-2xl rounded-bl-md px-4 py-3.5 flex items-center gap-1.5"
                    style={{ background: "rgba(255,255,255,0.08)", border: "1px solid rgba(255,255,255,0.10)" }}>
                    <span className="size-2 rounded-full animate-bounce" style={{ background: "#f3c565", animationDelay: "0ms" }} />
                    <span className="size-2 rounded-full animate-bounce" style={{ background: "#f3c565", animationDelay: "150ms" }} />
                    <span className="size-2 rounded-full animate-bounce" style={{ background: "#f3c565", animationDelay: "300ms" }} />
                  </div>
                </div>
              )}
              <div ref={bottomRef} />
            </>
          )}
        </div>

        {/* Barre d'entrée mobile */}
        <div className="px-4 pb-8 pt-3" style={{ background: "linear-gradient(0deg, rgba(11,18,32,0.98) 70%, transparent 100%)" }}>
          <form onSubmit={(e) => { e.preventDefault(); void send(draft); }} className="flex items-center gap-2">
            <div className="flex flex-1 items-center gap-2 rounded-2xl px-4 pr-2"
              style={{ background: "rgba(255,255,255,0.08)", border: "1px solid rgba(255,255,255,0.14)", minHeight: "52px" }}>
              <input value={draft} onChange={(e) => setDraft(e.target.value)} placeholder="Message à Grio…"
                className="flex-1 bg-transparent py-3.5 text-sm text-white outline-none placeholder:text-white/30"
                style={{ fontSize: "15px" }} />
              {!draft && (
                <button type="button" className="inline-flex size-9 items-center justify-center rounded-xl text-white/50 hover:text-white/80 transition-colors shrink-0">
                  <Mic className="size-4" />
                </button>
              )}
            </div>
            <button type="submit" disabled={busy || !draft.trim()} aria-label="Envoyer"
              className="inline-flex items-center justify-center rounded-2xl transition-all active:scale-95 disabled:opacity-40 shrink-0"
              style={{ background: draft.trim() ? "linear-gradient(135deg, #ef8e0e, #f3a020)" : "rgba(255,255,255,0.08)", border: "1px solid rgba(255,255,255,0.10)", minWidth: "52px", minHeight: "52px" }}>
              <Hi icon={SentIcon} size={18} className="text-white" />
            </button>
          </form>
        </div>
      </div>
    </>
  );
}



export function Onboarding() {
  const done = useYonwa((s: YonwaState) => s.onboardingDone);
  const complete = useYonwa((s: YonwaState) => s.completeOnboarding);
  const [step, setStep] = useState(0);
  const [style, setStyle] = useState("solo");
  const [interests, setInterests] = useState<string[]>([]);
  const [city, setCity] = useState("all");

  if (done) return null;

  const steps = [
    {
      q: "Tu voyages comment ?",
      hint: "Pour caler le rythme du groupe",
      options: [
        { v: "solo", l: "En solo" },
        { v: "couple", l: "En couple" },
        { v: "family", l: "En famille" },
        { v: "friends", l: "Entre amis" },
      ],
      multi: false,
      value: style,
      set: (v: string) => setStyle(v),
    },
    {
      q: "Qu’est-ce qui t’appelle ?",
      hint: "Plusieurs choix possibles",
      options: [
        { v: "danse", l: "Danse & musique" },
        { v: "gastronomie", l: "Gastronomie" },
        { v: "artisanat", l: "Artisanat" },
        { v: "culture", l: "Histoire & lieux" },
      ],
      multi: true,
      value: interests.join(","),
      set: (v: string) =>
        setInterests((prev) =>
          prev.includes(v) ? prev.filter((x) => x !== v) : [...prev, v],
        ),
    },
    {
      q: "Quelle région d’abord ?",
      hint: "On pourra tout explorer ensuite",
      options: [
        { v: "Cotonou", l: "Cotonou" },
        { v: "Ouidah", l: "Ouidah" },
        { v: "Abomey", l: "Abomey" },
        { v: "Ganvié", l: "Ganvié" },
        { v: "all", l: "Toutes" },
      ],
      multi: false,
      value: city,
      set: (v: string) => setCity(v),
    },
  ];
  const cur = steps[step];

  return (
    <div className="fixed inset-0 z-40 flex items-end justify-center bg-navy/45 sm:items-center">
      <div className="w-full max-w-lg rounded-t-[28px] bg-bg p-6 sm:rounded-[28px]">
        <p className="text-[11px] font-medium tracking-[0.18em] text-muted uppercase">
          {step + 1} / 3
        </p>
        <h2 className="mt-2 font-display text-3xl font-medium">{cur.q}</h2>
        <p className="mt-1 text-sm text-muted">{cur.hint}</p>
        <div className="mt-5 grid grid-cols-2 gap-2">
          {cur.options.map((o) => {
            const on = cur.multi
              ? interests.includes(o.v)
              : cur.value === o.v;
            return (
              <button
                key={o.v}
                type="button"
                onClick={() => cur.set(o.v)}
                className={cn(
                  "rounded-2xl px-4 py-4 text-left text-sm font-medium",
                  on
                    ? "bg-fg text-bg"
                    : "bg-surface text-fg shadow-[var(--shadow-border)]",
                )}
              >
                {o.l}
              </button>
            );
          })}
        </div>
        <div className="mt-6 flex justify-end">
          {step < 2 ? (
            <Button
              onClick={() => setStep((s) => s + 1)}
              className="gap-1.5"
            >
              Continuer
              <Hi icon={ArrowRight01Icon} size={16} />
            </Button>
          ) : (
            <Button
              onClick={() =>
                complete({
                  interests,
                  preferredCity: city,
                  travelStyle: style,
                })
              }
            >
              Entrer dans Yonwa
            </Button>
          )}
        </div>
        <button
          type="button"
          className="mt-3 w-full text-center text-xs text-faint"
          onClick={() =>
            complete({ interests: [], preferredCity: "all", travelStyle: "solo" })
          }
        >
          Passer
        </button>
      </div>
    </div>
  );
}

export function Splash() {
  return (
    <div className="fixed inset-0 z-[80] grid place-items-center overflow-hidden bg-[#fffaf2] text-[#20242d]">
      <div className="pointer-events-none absolute inset-0 bg-[radial-gradient(ellipse_at_50%_42%,rgba(255,174,66,0.18),transparent_48%)]" />
      <div className="relative flex flex-col items-center px-6 text-center" role="status" aria-live="polite" aria-label="Chargement de Yonwa">
        <img src="/yonwa.png" alt="Logo Yonwa" className="size-24 rounded-[28px] object-cover shadow-[0_12px_36px_rgba(239,142,14,0.16)]" />
        <p className="mt-5 font-display text-5xl font-bold tracking-[0.12em] text-[#20242d] sm:text-6xl">YONWA</p>
        <p className="mt-2 text-sm font-medium text-[#727784]">Expériences culturelles du Bénin</p>
        <div className="relative mt-12 grid size-16 place-items-center" aria-hidden="true">
          <span className="absolute inset-0 animate-ping rounded-full border border-[#ef8e0e]/35 [animation-duration:2s]" />
          <span className="absolute inset-2 rounded-full border-2 border-[#ef8e0e]/20" />
          <span className="absolute inset-2 animate-spin rounded-full border-2 border-transparent border-t-[#ef8e0e] [animation-duration:1.1s]" />
          <span className="size-2.5 animate-pulse rounded-full bg-[#ef8e0e]" />
        </div>
      </div>
    </div>
  );
}

export function RequireAuthLink({
  children,
  className,
}: {
  children: ReactNode;
  className?: string;
}) {
  return (
    <Link to="/profile" className={className}>
      {children}
    </Link>
  );
}
