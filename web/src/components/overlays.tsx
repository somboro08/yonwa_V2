import { useEffect, useLayoutEffect, useRef, useState, type ReactNode } from "react";
import { Link, useNavigate } from "@tanstack/react-router";
import {
  AiChat01Icon,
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
import { Sparkles } from "lucide-react";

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
  const open = useYonwa((state: YonwaState) => state.assistantOpen);
  const setOpen = useYonwa((state: YonwaState) => state.setAssistantOpen);
  const chat = useYonwa((state: YonwaState) => state.chat);
  const experiences = useYonwa((state: YonwaState) => state.experiences);
  const user = useYonwa((state: YonwaState) => state.user);
  const push = useYonwa((state: YonwaState) => state.pushChat);
  const [draft, setDraft] = useState("");
  const [busy, setBusy] = useState(false);
  const [visibleCount, setVisibleCount] = useState(5);
  const [loadingOlder, setLoadingOlder] = useState(false);
  const messageListRef = useRef<HTMLDivElement | null>(null);
  const pendingPrependHeight = useRef<number | null>(null);
  const shouldScrollToLatest = useRef(false);
  const visibleChat = chat.slice(-visibleCount);

  useLayoutEffect(() => {
    const list = messageListRef.current;
    if (!list) return;

    if (pendingPrependHeight.current !== null) {
      list.scrollTop += list.scrollHeight - pendingPrependHeight.current;
      pendingPrependHeight.current = null;
      setLoadingOlder(false);
      return;
    }

    if (shouldScrollToLatest.current || open) {
      list.scrollTop = list.scrollHeight;
      shouldScrollToLatest.current = false;
    }
  }, [chat, busy, open, visibleCount]);

  function loadOlderMessages() {
    if (loadingOlder || visibleCount >= chat.length) return;
    const list = messageListRef.current;
    if (list) pendingPrependHeight.current = list.scrollHeight;
    setLoadingOlder(true);
    setVisibleCount((count) => Math.min(count + 5, chat.length));
  }

  function handleMessageListScroll() {
    const list = messageListRef.current;
    if (list && list.scrollTop <= 24) loadOlderMessages();
  }

  async function send(text: string) {
    const message = text.trim();
    if (!message || busy) return;

    shouldScrollToLatest.current = true;
    setDraft("");
    setBusy(true);
    try {
      await push({ role: "user", content: message, experienceIds: [] });
      const response = await askGrio({
        data: { message, catalog: experiences, history: chat, user },
      });
      const content = response.notice
        ? "> ℹ️ " + response.notice + "\n\n" + response.message
        : response.message;
      await push({ role: "assistant", content, experienceIds: response.experienceIds });
    } catch (error) {
      const userMessage = error instanceof Error
        ? error.message
        : "Grio n'a pas pu traiter ta demande. Réessaie dans quelques instants.";
      await push({ role: "assistant", content: userMessage, experienceIds: [] });
    } finally {
      setBusy(false);
    }
  }

  if (!open) return null;

  return (
    <div className="fixed inset-0 z-50 flex justify-end">
      <button
        type="button"
        className="absolute inset-0 bg-navy/45 backdrop-blur-[2px]"
        aria-label="Fermer Grio"
        onClick={() => setOpen(false)}
      />
      <aside className="relative flex h-[100dvh] w-full min-w-0 flex-col bg-bg text-fg shadow-[var(--shadow-border)] sm:max-w-md">
        <header className="flex shrink-0 items-center gap-3 border-b border-border px-4 pb-3 pt-[max(1rem,env(safe-area-inset-top))]">
          <span className="inline-flex size-10 shrink-0 items-center justify-center rounded-full bg-primary text-primary-fg">
            <Hi icon={AiChat01Icon} size={18} />
          </span>
          <div className="min-w-0 flex-1">
            <p className="font-display text-lg font-semibold leading-tight">Grio</p>
            <p className="text-xs text-muted">Assistant IA · Yonwa</p>
          </div>
          <button
            type="button"
            className="inline-flex size-10 shrink-0 items-center justify-center rounded-full text-muted transition-colors hover:bg-raised hover:text-fg"
            onClick={() => setOpen(false)}
            aria-label="Fermer"
          >
            <Hi icon={Cancel01Icon} size={18} />
          </button>
        </header>

        <div
          ref={messageListRef}
          onScroll={handleMessageListScroll}
          className="min-h-0 flex-1 space-y-4 overflow-y-auto overscroll-contain px-4 py-4"
        >
          {chat.length === 0 ? (
            <div className="flex min-h-full flex-col justify-center pb-8">
              <div className="mb-5 inline-flex size-14 items-center justify-center rounded-2xl bg-primary/10 text-primary">
                <Sparkles className="size-7" />
              </div>
              <h2 className="font-display text-2xl font-semibold leading-tight">Où veux-tu aller ?</h2>
              <p className="mt-2 max-w-sm text-sm leading-relaxed text-muted">
                Une ville, une envie, un rythme. Grio t'aide à découvrir les expériences qui te correspondent au Bénin.
              </p>
              <div className="mt-6 flex flex-wrap gap-2">
                {SUGGESTIONS.map((suggestion) => (
                  <button
                    key={suggestion}
                    type="button"
                    onClick={() => void send(suggestion)}
                    className="rounded-full border border-border bg-surface px-3.5 py-2.5 text-left text-sm shadow-[var(--shadow-border)] transition-colors hover:bg-raised active:scale-[0.98]"
                  >
                    {suggestion}
                  </button>
                ))}
              </div>
            </div>
          ) : (
            <>
              {visibleCount < chat.length ? (
                <button
                  type="button"
                  onClick={loadOlderMessages}
                  disabled={loadingOlder}
                  className="mx-auto block rounded-full px-3 py-1.5 text-xs text-muted transition-colors hover:bg-raised disabled:opacity-60"
                  aria-label="Charger les cinq messages précédents"
                >
                  {loadingOlder ? "Chargement des messages…" : "Afficher les 5 messages précédents"}
                </button>
              ) : null}
              {visibleChat.map((item) => (
                <div
                  key={item.id}
                  className={cn("flex w-full min-w-0 gap-2.5", item.role === "user" ? "justify-end" : "justify-start")}
                >
                  {item.role === "assistant" ? (
                    <span className="mt-auto inline-flex size-7 shrink-0 items-center justify-center rounded-full bg-primary/10 text-primary">
                      <Sparkles className="size-3.5" />
                    </span>
                  ) : null}
                  <div className="min-w-0 max-w-[88%] sm:max-w-[90%]">
                    <div className={cn(
                      "min-w-0 rounded-2xl px-3.5 py-3 text-sm leading-relaxed",
                      item.role === "user"
                        ? "rounded-br-md bg-primary text-primary-fg"
                        : "rounded-bl-md bg-surface shadow-[var(--shadow-border)]",
                    )}>
                      {item.role === "assistant"
                        ? <ChatMarkdown content={item.content} />
                        : <p className="whitespace-pre-wrap break-words">{item.content}</p>}
                    </div>
                    {item.role === "assistant" && item.experienceIds.length > 0 ? (
                      <div className="mt-2 space-y-2">
                        {item.experienceIds.map((id) => {
                          const experience = experiences.find((entry) => entry.id === id);
                          return experience ? <ExperienceRow key={id} experience={experience} /> : null;
                        })}
                      </div>
                    ) : null}
                  </div>
                </div>
              ))}
              {busy ? (
                <div className="flex items-center gap-2.5 text-sm text-muted" role="status" aria-live="polite">
                  <span className="inline-flex size-7 shrink-0 items-center justify-center rounded-full bg-primary/10 text-primary">
                    <Sparkles className="size-3.5" />
                  </span>
                  <span className="inline-flex items-center gap-1.5 rounded-2xl bg-surface px-3.5 py-3 shadow-[var(--shadow-border)]">
                    Grio prépare une réponse
                    <span className="inline-flex gap-1" aria-hidden="true">
                      <span className="size-1 animate-bounce rounded-full bg-current [animation-delay:0ms]" />
                      <span className="size-1 animate-bounce rounded-full bg-current [animation-delay:150ms]" />
                      <span className="size-1 animate-bounce rounded-full bg-current [animation-delay:300ms]" />
                    </span>
                  </span>
                </div>
              ) : null}
            </>
          )}
        </div>

        <form
          className="shrink-0 border-t border-border bg-bg px-3 pb-[max(0.75rem,env(safe-area-inset-bottom))] pt-3"
          onSubmit={(event) => { event.preventDefault(); void send(draft); }}
        >
          <div className="flex min-w-0 items-center gap-2 rounded-2xl border border-border bg-surface p-1.5 shadow-[var(--shadow-border)]">
            <input
              value={draft}
              onChange={(event) => setDraft(event.target.value)}
              placeholder="Écris à Grio…"
              aria-label="Ton message à Grio"
              autoComplete="off"
              className="h-11 min-w-0 flex-1 bg-transparent px-3 text-base outline-none placeholder:text-faint sm:text-sm"
            />
            <button
              type="submit"
              disabled={busy || !draft.trim()}
              className="inline-flex size-10 shrink-0 items-center justify-center rounded-xl bg-primary text-primary-fg transition-opacity disabled:cursor-not-allowed disabled:opacity-40"
              aria-label="Envoyer le message"
            >
              <Hi icon={SentIcon} size={17} />
            </button>
          </div>
        </form>
      </aside>
    </div>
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
