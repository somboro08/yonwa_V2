import { useEffect, useMemo, useState, type ReactNode } from "react";
import { Link, useNavigate, useRouterState } from "@tanstack/react-router";
import {
  AiChat01Icon,
  ArrowLeft01Icon,
  Notification01Icon,
  Calendar03Icon,
  Compass01Icon,
  FavouriteIcon,
  Home01Icon,
  Moon02Icon,
  PlusSignIcon,
  Search01Icon,
  Sun01Icon,
  UserIcon,
} from "@/lib/hi";
import { Hi } from "@/lib/icons";
import { cn } from "@/lib/utils";
import { useYonwa, type YonwaState } from "@/lib/yonwa/store";
import { AuthSheet, AssistantSheet, Onboarding, Splash } from "./overlays";
import { Toaster } from "sonner";
import { getLocalUser, getSupabase, getSupabaseSession, loadNotifications } from "@/lib/yonwa/supabase";

const NAV = [
  { to: "/", label: "Accueil", icon: Home01Icon, key: "home" },
  { to: "/publish", label: "Publier", icon: PlusSignIcon, key: "publish" },
  { to: "/notifications", label: "Alertes", icon: Notification01Icon, key: "notifications" },
  { to: "/explore", label: "Explorer", icon: Compass01Icon, key: "explore" },
  { to: "/bookings", label: "Réservations", icon: Calendar03Icon, key: "book" },
  { to: "/favorites", label: "Favoris", icon: FavouriteIcon, key: "favorites" },
  { to: "__assistant", label: "Assistant", icon: AiChat01Icon, key: "grio" },
  { to: "/profile", label: "Profil", icon: UserIcon, key: "profile" },
] as const;

const MOBILE_NAV = [
  { to: "/", label: "Accueil", icon: Home01Icon, key: "home" },
  { to: "/explore", label: "Explorer", icon: Compass01Icon, key: "explore" },
  { to: "__assistant", label: "Griot", icon: AiChat01Icon, key: "grio" },
  { to: "/bookings", label: "Réservations", icon: Calendar03Icon, key: "book" },
  { to: "/profile", label: "Profil", icon: UserIcon, key: "profile" },
] as const;

function useActive() {
  const path = useRouterState({ select: (s: { location: { pathname: string } }) => s.location.pathname });
  return path;
}

export function AppFrame({ children }: { children: ReactNode }) {
  const path = useActive();
  const navigate = useNavigate();
  const [hydrated, setHydrated] = useState(false);
  const theme = useYonwa((s: YonwaState) => s.theme);
  const toggleTheme = useYonwa((s: YonwaState) => s.toggleTheme);
  const user = useYonwa((s: YonwaState) => s.user);
  const setAuth = useYonwa((s: YonwaState) => s.setAuthOpen);
  const setAssistant = useYonwa((s: YonwaState) => s.setAssistantOpen);
  const splashSeen = useYonwa((s: YonwaState) => s.splashSeen);
  const setSplash = useYonwa((s: YonwaState) => s.setSplashSeen);
  const hydrateCatalog = useYonwa((s: YonwaState) => s.hydrateCatalog);
  const hydrateAccount = useYonwa((s: YonwaState) => s.hydrateAccount);
  const setUser = useYonwa((s: YonwaState) => s.setUser);
  const experiences = useYonwa((s: YonwaState) => s.experiences);
  const [query, setQuery] = useState("");
  const [searchFocused, setSearchFocused] = useState(false);
  const [unreadNotifications, setUnreadNotifications] = useState(0);
  const suggestions = useMemo(() => {
    const needle = query.trim().toLowerCase();
    if (!needle) return { experienceSuggestions: [], artisans: [] };
    const experienceSuggestions = experiences.filter((item) => `${item.title} ${item.city} ${item.category} ${item.guideName}`.toLowerCase().includes(needle)).slice(0, 5);
    const artisans = experiences.filter((item, index, list) => list.findIndex((candidate) => candidate.guideId === item.guideId) === index && item.guideName.toLowerCase().includes(needle)).slice(0, 3);
    return { experienceSuggestions, artisans };
  }, [experiences, query]);

  useEffect(() => {
    setHydrated(true);
  }, []);

  useEffect(() => {
    void hydrateCatalog();
    const sb = getSupabase();
    if (!sb) return;
    let active = true;
    void getSupabaseSession().then(async (session) => {
      if (!active || !session?.user) return;
      await hydrateAccount(await getLocalUser(session.user));
    });
    const { data } = sb.auth.onAuthStateChange((_event, session) => {
      if (!session?.user) {
        setUser(null);
        return;
      }
      void getLocalUser(session.user).then((localUser) => hydrateAccount(localUser));
    });
    return () => {
      active = false;
      data.subscription.unsubscribe();
    };
  }, [hydrateAccount, hydrateCatalog, setUser]);

  useEffect(() => {
    document.documentElement.classList.toggle("dark", theme === "dark");
  }, [theme]);

  useEffect(() => {
    if (splashSeen) return;
    const t = window.setTimeout(setSplash, 1600);
    return () => window.clearTimeout(t);
  }, [splashSeen, setSplash]);

  useEffect(() => {
    if (!user) {
      setUnreadNotifications(0);
      return;
    }
    void loadNotifications(user.id).then((items) => setUnreadNotifications(items.filter((item) => !item.read).length));
  }, [user]);

  const hideChrome =
    path.startsWith("/experience/") || path.startsWith("/event/") || path.startsWith("/artisan/");
  // The home hero is full-bleed: its header floats over the image (no white
  // band) and the content column drops its max-width so the picture reaches
  // the right edge.
  const isHome = path === "/";
  // The header stays pinned on the home page. While the hero is behind it, it
  // is a transparent overlay; as soon as the hero has been scrolled past, it
  // switches to the standard header style so it always remains visible.
  const [heroPassed, setHeroPassed] = useState(false);
  useEffect(() => {
    if (!isHome) {
      setHeroPassed(false);
      return;
    }
    const measure = () => {
      const hero = document.querySelector("[data-hero-section]");
      const bottom = hero ? hero.getBoundingClientRect().bottom : 0;
      setHeroPassed(bottom <= 72);
    };
    measure();
    window.addEventListener("scroll", measure, { passive: true });
    window.addEventListener("resize", measure);
    return () => {
      window.removeEventListener("scroll", measure);
      window.removeEventListener("resize", measure);
    };
  }, [isHome]);
  const overlay = isHome && !heroPassed;

  return (
    <div className="min-h-dvh bg-bg text-fg">
      {hydrated && !splashSeen ? <Splash onDone={setSplash} /> : null}
      {hydrated && splashSeen ? <Onboarding /> : null}
      <AuthSheet />
      <AssistantSheet />
      <Toaster position="top-center" richColors={false} />

      <div className="flex min-h-dvh w-full">
        <aside className="sticky top-0 z-30 hidden h-dvh w-[118px] shrink-0 flex-col items-center border-r border-border bg-surface py-6 lg:flex">
          <Link to="/" aria-label="Yonwa" className="flex flex-col items-center gap-1.5">
            <img
              src="/yonwa.png"
              alt="Yonwa"
              className="size-11 rounded-xl object-cover shadow-[var(--shadow-border)]"
            />
            <span className="text-[10px] font-semibold tracking-[0.32em] text-fg">YONWA</span>
          </Link>
          <nav className="mt-7 flex flex-1 flex-col items-center gap-1.5">
            {NAV.filter((n) => n.key !== "profile").map((n) => {
              const isGrio = n.key === "grio";
              const active = !isGrio && path === n.to;
              const className = cn(
                "flex w-[96px] flex-col items-center gap-1 rounded-2xl px-1.5 py-2.5 transition-colors duration-200",
                active
                  ? "bg-navy text-white shadow-[0_10px_22px_-12px_rgba(11,18,32,0.9)] ring-1 ring-white/10"
                  : "text-fg hover:bg-raised",
              );
              const label = (
                <span
                  className={cn(
                    "max-w-full truncate text-[10px] font-medium tracking-wide",
                    active ? "text-white" : "text-muted",
                  )}
                >
                  {n.label}
                </span>
              );
              if (isGrio) {
                return (
                  <button
                    key={n.key}
                    type="button"
                    title={n.label}
                    onClick={() => setAssistant(true)}
                    className={className}
                  >
                    <Hi icon={n.icon} size={20} />
                    {label}
                  </button>
                );
              }
              return (
                <div key={n.key} className="relative">
                  <Link to={n.to} title={n.label} className={className}>
                    <Hi icon={n.icon} size={20} />
                    {label}
                  </Link>
                  {n.key === "notifications" && unreadNotifications > 0 ? (
                    <span className="absolute top-1 right-3 inline-flex min-w-4 translate-x-1 items-center justify-center rounded-full bg-primary px-1 text-[9px] font-bold text-primary-fg">
                      {unreadNotifications > 9 ? "9+" : unreadNotifications}
                    </span>
                  ) : null}
                </div>
              );
            })}
          </nav>
          <Link
            to="/profile"
            title="Profil"
            className={cn(
              "flex w-[96px] flex-col items-center gap-1 rounded-2xl px-1.5 py-2.5 transition-colors duration-200",
              path === "/profile"
                ? "bg-navy text-white ring-1 ring-white/10"
                : "text-fg hover:bg-raised",
            )}
          >
            <Hi icon={UserIcon} size={20} />
            <span
              className={cn(
                "text-[10px] font-medium tracking-wide",
                path === "/profile" ? "text-white" : "text-muted",
              )}
            >
              Profil
            </span>
          </Link>
        </aside>

        <div className="relative flex min-w-0 flex-1 flex-col">
          <header
            className={cn(
              "px-4 py-3 md:px-8",
              isHome
                ? overlay
                  ? "fixed inset-x-0 top-0 z-40 border-b border-transparent bg-linear-to-b from-black/45 via-black/10 to-transparent lg:left-[118px]"
                  : "fixed inset-x-0 top-0 z-40 border-b border-border/70 bg-bg/85 backdrop-blur-xl transition-colors duration-300 lg:left-[118px]"
                : "sticky top-0 z-20 border-b border-border/70 bg-bg/80 backdrop-blur-xl",
            )}
          >
            <div className="flex w-full max-w-[1400px] items-center gap-3">
              {hideChrome ? (
                <button
                  type="button"
                  onClick={() => window.history.back()}
                  className="inline-flex size-11 items-center justify-center rounded-full bg-surface shadow-[var(--shadow-border)]"
                  aria-label="Retour"
                >
                  <Hi icon={ArrowLeft01Icon} size={18} />
                </button>
              ) : isHome ? (
                <Link
                  to="/"
                  className={cn(
                    "font-display text-base font-medium uppercase tracking-[0.34em] md:text-lg",
                    overlay ? "text-white" : "text-fg",
                  )}
                >
                  Yonwa
                </Link>
              ) : (
                <Link to="/" className="lg:hidden">
                  <span className="font-display text-2xl italic">yonwa</span>
                </Link>
              )}
              <Link
                to="/explore"
                className="hidden"
              >
                <Hi icon={Search01Icon} size={16} />
                Rechercher une expérience, une ville…
              </Link>
              <div
                className={cn(
                  "relative hidden min-w-0 flex-1 md:block md:max-w-md",
                  overlay ? "mx-auto" : "ml-auto",
                )}
              >
                <div
                  className={cn(
                    "flex h-11 items-center gap-2 rounded-full px-4 text-sm",
                    overlay
                      ? "border border-white/30 bg-white/10 text-white/80 backdrop-blur-md"
                      : "bg-surface text-faint shadow-[var(--shadow-border)]",
                  )}
                >
                  <Hi icon={Search01Icon} size={16} />
                  <input value={query} onChange={(event) => setQuery(event.target.value)} onFocus={() => setSearchFocused(true)} onBlur={() => window.setTimeout(() => setSearchFocused(false), 150)} onKeyDown={(event) => { if (event.key === "Enter" && suggestions.experienceSuggestions[0]) void navigate({ to: "/experience/$id", params: { id: suggestions.experienceSuggestions[0].id } }); }} placeholder="Rechercher une expérience, un artisan..." className={cn(
                      "h-full min-w-0 flex-1 bg-transparent text-sm outline-none",
                      overlay
                        ? "text-white placeholder:text-white/70"
                        : "text-fg placeholder:text-faint",
                    )} />
                </div>
                {searchFocused && query.trim() ? <div className="absolute top-13 right-0 left-0 z-40 overflow-hidden rounded-2xl bg-surface p-2 shadow-[var(--shadow-border-hover)]">
                  {suggestions.experienceSuggestions.map((item) => <button key={item.id} type="button" onMouseDown={() => void navigate({ to: "/experience/$id", params: { id: item.id } })} className="flex w-full items-center gap-3 rounded-xl px-3 py-2 text-left hover:bg-raised"><img src={item.images[0]} alt="" className="size-9 rounded-lg object-cover" /><span className="min-w-0"><span className="block truncate text-sm font-medium">{item.title}</span><span className="block truncate text-xs text-muted">Expérience · {item.city}</span></span></button>)}
                  {suggestions.artisans.map((item) => <button key={`artisan-${item.guideId}`} type="button" onMouseDown={() => void navigate({ to: "/artisan/$id", params: { id: item.guideId } })} className="flex w-full items-center gap-3 rounded-xl px-3 py-2 text-left hover:bg-raised"><span className="inline-flex size-9 items-center justify-center rounded-full bg-primary text-sm font-semibold text-primary-fg">{item.guideName.slice(0, 1)}</span><span className="min-w-0"><span className="block truncate text-sm font-medium">{item.guideName}</span><span className="block truncate text-xs text-muted">Artisan / guide local</span></span></button>)}
                  {!suggestions.experienceSuggestions.length && !suggestions.artisans.length ? <p className="px-3 py-3 text-sm text-muted">Aucun résultat pour le moment.</p> : null}
                </div> : null}
              </div>
              <button
                type="button"
                onClick={toggleTheme}
                className={cn(
                  "ml-auto inline-flex size-11 items-center justify-center rounded-full transition-colors md:ml-0",
                  overlay
                    ? "border border-white/30 bg-white/10 text-white backdrop-blur-md hover:bg-white/20"
                    : "bg-surface shadow-[var(--shadow-border)]",
                )}
                aria-label="Thème"
              >
                <Hi icon={theme === "dark" ? Sun01Icon : Moon02Icon} size={18} />
              </button>
              <Link
                to="/conversations"
                className={cn(
                  "hidden size-11 items-center justify-center rounded-full transition-colors sm:inline-flex",
                  overlay
                    ? "border border-white/30 bg-white/10 text-white backdrop-blur-md hover:bg-white/20"
                    : "bg-surface shadow-[var(--shadow-border)]",
                )}
                aria-label="Messages"
              >
                <Hi icon={AiChat01Icon} size={18} />
              </Link>
              {user ? (
                <Link
                  to="/profile"
                  className="inline-flex size-11 items-center justify-center rounded-full bg-primary text-sm font-semibold text-primary-fg"
                >
                  {user.displayName.slice(0, 1).toUpperCase()}
                </Link>
              ) : (
                <button
                  type="button"
                  onClick={() => setAuth(true)}
                  className={cn(
                    "hidden h-11 rounded-full px-4 text-sm font-medium transition-colors sm:inline-flex sm:items-center",
                    overlay
                      ? "bg-navy text-white hover:bg-navy/80"
                      : "bg-fg text-bg",
                  )}
                >
                  Se connecter
                </button>
              )}
            </div>
          </header>

          <main className={cn("flex-1", hideChrome ? "pb-8" : "pb-28 lg:pb-10")}>
            <div className={cn("w-full", isHome ? "" : "max-w-[1400px]")}>
              {children}
            </div>
          </main>
        </div>
      </div>

      {!hideChrome ? (
        <nav className="fixed inset-x-0 bottom-0 z-30 px-3 pb-[max(12px,env(safe-area-inset-bottom))] lg:hidden">
          <div className="mx-auto flex h-[68px] max-w-lg items-center justify-around rounded-[24px] bg-surface shadow-[var(--shadow-border)]">
            {MOBILE_NAV.map((n) => {
              const active = n.to !== "__assistant" && path === n.to;
              const isGrio = n.key === "grio";
              if (isGrio) {
                return (
                  <button
                    key={n.key}
                    type="button"
                    onClick={() => setAssistant(true)}
                    className="-mt-7 inline-flex size-[54px] items-center justify-center rounded-full bg-primary text-primary-fg shadow-[0_10px_24px_-8px_rgba(239,142,14,0.7)]"
                    aria-label="Grio"
                  >
                    <Hi icon={n.icon} size={22} />
                  </button>
                );
              }
              return (
                <Link
                  key={n.key}
                  to={n.to}
                  className={cn(
                    "flex min-w-[56px] flex-col items-center gap-0.5 pt-1 text-[10px] font-medium",
                    active ? "text-fg" : "text-faint",
                  )}
                >
                  <Hi icon={n.icon} size={20} />
                  {n.label}
                </Link>
              );
            })}
          </div>
        </nav>
      ) : null}
    </div>
  );
}
