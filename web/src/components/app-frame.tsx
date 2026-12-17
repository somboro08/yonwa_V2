import { useEffect, useMemo, useState, type ReactNode } from "react";
import { Link, useNavigate, useRouter, useRouterState } from "@tanstack/react-router";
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
import { CITIES } from "@/lib/yonwa/types";
import { AuthSheet, AssistantSheet, Onboarding, Splash } from "./overlays";
import { HeaderPhraseCarousel } from "./header-phrase-carousel";
import { NavigationProgress } from "./navigation-progress";
import { Toaster } from "sonner";
import { getLocalUser, getSupabase, getSupabaseSession, loadNotifications } from "@/lib/yonwa/supabase";

const HEADER_NAV = [
  { to: "/", label: "Accueil", key: "home" },
  { to: "/explore", label: "Explorer", key: "explore" },
  { to: "/bookings", label: "Réservations", key: "book" },
  { to: "/favorites", label: "Favoris", key: "favorites" },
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
  const isHome = path === "/";
  const navigate = useNavigate();
  const router = useRouter();
  const preloadRoute = router.preloadRoute;
  const [hydrated, setHydrated] = useState(false);
  const theme = useYonwa((s: YonwaState) => s.theme);
  const toggleTheme = useYonwa((s: YonwaState) => s.toggleTheme);
  const user = useYonwa((s: YonwaState) => s.user);
  const setAuth = useYonwa((s: YonwaState) => s.setAuthOpen);
  const setAssistant = useYonwa((s: YonwaState) => s.setAssistantOpen);
  const catalogLoading = useYonwa((s: YonwaState) => s.catalogLoading);
  const setSplash = useYonwa((s: YonwaState) => s.setSplashSeen);
  const [splashDismissed, setSplashDismissed] = useState(false);
  const hydrateCatalog = useYonwa((s: YonwaState) => s.hydrateCatalog);
  const hydrateAccount = useYonwa((s: YonwaState) => s.hydrateAccount);
  const setUser = useYonwa((s: YonwaState) => s.setUser);
  const experiences = useYonwa((s: YonwaState) => s.experiences);
  const [query, setQuery] = useState("");
  const [citySel, setCitySel] = useState("");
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
    if (import.meta.env.PROD && "serviceWorker" in navigator) {
      void navigator.serviceWorker.register("/sw.js").catch(() => undefined);
    }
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
    if (splashDismissed || !hydrated || (isHome && catalogLoading)) return;
    const t = window.setTimeout(() => {
      setSplashDismissed(true);
      setSplash();
    }, 900);
    return () => window.clearTimeout(t);
  }, [splashDismissed, hydrated, isHome, catalogLoading, setSplash]);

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
      <NavigationProgress />
      {hydrated && !splashDismissed ? <Splash /> : null}
      {hydrated && splashDismissed ? <Onboarding /> : null}
      <AuthSheet />
      <AssistantSheet />
      <Toaster position="top-center" richColors={false} />

      <div className="flex min-h-dvh w-full">
        <div className="relative flex min-w-0 flex-1 flex-col">
          <header
            className={cn(
              "px-4 md:px-8",
              isHome
                ? overlay
                  ? "fixed inset-x-0 top-0 z-40 border-b border-transparent bg-linear-to-b from-black/45 via-black/10 to-transparent"
                  : "fixed inset-x-0 top-0 z-40 border-b border-border/70 bg-bg/85 backdrop-blur-xl transition-colors duration-300"
                : "sticky top-0 z-20 border-b border-border/70 bg-bg/80 backdrop-blur-xl",
            )}
          >
            {/* Ligne 1 : logo · navigation · carrousel · actions */}
            <div className="relative mx-auto flex h-16 w-full max-w-[1400px] items-center gap-2 md:gap-3">
              {hideChrome ? (
                <button
                  type="button"
                  onClick={() => window.history.back()}
                  className="inline-flex size-10 items-center justify-center rounded-full bg-surface shadow-[var(--shadow-border)]"
                  aria-label="Retour"
                >
                  <Hi icon={ArrowLeft01Icon} size={18} />
                </button>
              ) : (
                <Link to="/" aria-label="Yonwa — accueil" className="flex shrink-0 items-center gap-2">
                  <img src="/yonwa.png" alt="Yonwa" className="size-9 rounded-lg object-cover" />
                  <span
                    className={cn(
                      "text-sm font-bold tracking-[0.22em]",
                      overlay ? "text-white" : "text-fg",
                    )}
                  >
                    YONWA
                  </span>
                </Link>
              )}

              {!hideChrome ? (
                <nav className="ml-4 hidden items-center gap-1 lg:flex" aria-label="Navigation principale">
                  {HEADER_NAV.map((n) => {
                    const active = path === n.to;
                    return (
                      <Link
                        key={n.key}
                        to={n.to}
                        className={cn(
                          "relative px-3 py-2 text-sm transition-colors",
                          active
                            ? cn("font-bold", overlay ? "text-white" : "text-fg")
                            : overlay
                              ? "font-medium text-white/70 hover:text-white"
                              : "font-medium text-muted hover:text-fg",
                        )}
                      >
                        {n.label}
                        {active ? (
                          <span
                            className={cn(
                              "absolute inset-x-3 -bottom-0.5 h-0.5 rounded-full",
                              overlay ? "bg-white" : "bg-fg",
                            )}
                          />
                        ) : null}
                      </Link>
                    );
                  })}
                </nav>
              ) : null}

              {/* Carrousel des phrases du hero, centré sur la ligne 1 (desktop large) */}
              {!hideChrome ? (
                <div className="pointer-events-none absolute inset-0 hidden items-center justify-center xl:flex">
                  <div className="pointer-events-auto">
                    <HeaderPhraseCarousel overlay={overlay} />
                  </div>
                </div>
              ) : null}

              <div className="ml-auto flex items-center gap-1.5 md:gap-2">
                {!hideChrome ? (
                  <button
                    type="button"
                    onClick={() => setAssistant(true)}
                    className={cn(
                      "inline-flex size-10 items-center justify-center rounded-full transition-colors",
                      overlay
                        ? "border border-white/30 bg-white/10 text-white backdrop-blur-md hover:bg-white/20"
                        : "text-fg hover:bg-raised",
                    )}
                    aria-label="Assistant Grio"
                    title="Assistant Grio"
                  >
                    <Hi icon={AiChat01Icon} size={18} />
                  </button>
                ) : null}
                <button
                  type="button"
                  onClick={toggleTheme}
                  className={cn(
                    "inline-flex size-10 items-center justify-center rounded-full transition-colors",
                    overlay
                      ? "border border-white/30 bg-white/10 text-white backdrop-blur-md hover:bg-white/20"
                      : "text-fg hover:bg-raised",
                  )}
                  aria-label="Thème"
                >
                  <Hi icon={theme === "dark" ? Sun01Icon : Moon02Icon} size={18} />
                </button>
                {!hideChrome ? (
                  <Link
                    to="/notifications"
                    className={cn(
                      "relative inline-flex size-10 items-center justify-center rounded-full transition-colors",
                      overlay
                        ? "border border-white/30 bg-white/10 text-white backdrop-blur-md hover:bg-white/20"
                        : "text-fg hover:bg-raised",
                    )}
                    aria-label="Notifications"
                  >
                    <Hi icon={Notification01Icon} size={18} />
                    {unreadNotifications > 0 ? (
                      <span className="absolute top-0.5 right-0.5 inline-flex min-w-4 items-center justify-center rounded-full bg-primary px-1 text-[9px] font-bold text-primary-fg">
                        {unreadNotifications > 9 ? "9+" : unreadNotifications}
                      </span>
                    ) : null}
                  </Link>
                ) : null}
                <Link
                  to="/conversations"
                  className={cn(
                    "hidden size-10 items-center justify-center rounded-full transition-colors sm:inline-flex",
                    overlay
                      ? "border border-white/30 bg-white/10 text-white backdrop-blur-md hover:bg-white/20"
                      : "text-fg hover:bg-raised",
                  )}
                  aria-label="Messages"
                >
                  <Hi icon={AiChat01Icon} size={18} />
                </Link>
                {!hideChrome ? (
                  <Link
                    to="/publish"
                    className={cn(
                      "ml-1 hidden h-10 items-center rounded-full border px-4 text-sm font-bold transition-colors md:inline-flex",
                      overlay
                        ? "border-white/40 text-white hover:bg-white/10"
                        : "border-border text-fg hover:border-fg",
                    )}
                  >
                    Publier
                  </Link>
                ) : null}
                {user ? (
                  <Link
                    to="/profile"
                    className="inline-flex size-10 items-center justify-center rounded-full bg-primary text-sm font-bold text-primary-fg"
                    aria-label="Profil"
                  >
                    {user.displayName.slice(0, 1).toUpperCase()}
                  </Link>
                ) : (
                  <button
                    type="button"
                    onClick={() => setAuth(true)}
                    className="hidden h-10 items-center rounded-full bg-fg px-4 text-sm font-bold text-bg sm:inline-flex"
                  >
                    Se connecter
                  </button>
                )}
              </div>
            </div>

            {/* Ligne 2 : recherche façon Airbnb (desktop) */}
            {!hideChrome ? (
              <div className="mx-auto hidden w-full max-w-[1400px] pb-3 md:block">
                <form
                  onSubmit={(event) => {
                    event.preventDefault();
                    setSearchFocused(false);
                    void navigate({
                      to: "/explore",
                      search: { q: query.trim(), city: citySel || null },
                    });
                  }}
                  className={cn(
                    "relative mx-auto flex w-full max-w-2xl items-center rounded-full border",
                    overlay
                      ? "border-white/30 bg-white/10 backdrop-blur-md"
                      : "border-border bg-surface shadow-[var(--shadow-border)]",
                  )}
                  role="search"
                >
                  <label
                    className={cn(
                      "min-w-0 flex-[1.5] px-5 py-2",
                      overlay ? "text-white" : "text-fg",
                    )}
                  >
                    <span className="block text-[11px] font-bold tracking-wide">Recherche</span>
                    <input
                      value={query}
                      onChange={(event) => setQuery(event.target.value)}
                      onFocus={() => setSearchFocused(true)}
                      onBlur={() => window.setTimeout(() => setSearchFocused(false), 150)}
                      placeholder="Expérience, artisan, ville…"
                      className={cn(
                        "h-6 w-full bg-transparent text-sm outline-none",
                        overlay ? "placeholder:text-white/70" : "placeholder:text-faint",
                      )}
                    />
                  </label>
                  <span
                    aria-hidden
                    className={cn("h-8 w-px", overlay ? "bg-white/25" : "bg-border")}
                  />
                  <label
                    className={cn(
                      "hidden min-w-0 flex-1 px-5 py-2 sm:block",
                      overlay ? "text-white" : "text-fg",
                    )}
                  >
                    <span className="block text-[11px] font-bold tracking-wide">Ville</span>
                    <select
                      value={citySel}
                      onChange={(event) => setCitySel(event.target.value)}
                      className="h-6 w-full cursor-pointer appearance-none bg-transparent text-sm outline-none"
                    >
                      <option value="">Tout le Bénin</option>
                      {CITIES.map((c) => (
                        <option key={c} value={c} className="text-black">
                          {c}
                        </option>
                      ))}
                    </select>
                  </label>
                  <button
                    type="submit"
                    aria-label="Rechercher"
                    className="mr-2 inline-flex size-10 shrink-0 items-center justify-center rounded-full bg-primary text-primary-fg transition-transform hover:scale-105"
                  >
                    <Hi icon={Search01Icon} size={17} />
                  </button>
                  {searchFocused && query.trim() ? (
                    <div className="absolute top-[calc(100%+8px)] right-0 left-0 z-40 overflow-hidden rounded-2xl bg-surface p-2 text-fg shadow-[var(--shadow-border-hover)]">
                      {suggestions.experienceSuggestions.map((item) => (
                        <button
                          key={item.id}
                          type="button"
                          onMouseDown={() =>
                            void navigate({
                              to: "/experience/$id",
                              params: { id: item.id },
                            })
                          }
                          onMouseEnter={() =>
                            void preloadRoute({
                              to: "/experience/$id",
                              params: { id: item.id },
                            })
                          }
                          className="flex w-full items-center gap-3 rounded-xl px-3 py-2 text-left hover:bg-raised"
                        >
                          <img src={item.images[0]} alt="" className="size-9 rounded-lg object-cover" />
                          <span className="min-w-0">
                            <span className="block truncate text-sm font-bold">{item.title}</span>
                            <span className="block truncate text-xs text-muted">
                              Expérience · {item.city}
                            </span>
                          </span>
                        </button>
                      ))}
                      {suggestions.artisans.map((item) => (
                        <button
                          key={`artisan-${item.guideId}`}
                          type="button"
                          onMouseDown={() =>
                            void navigate({
                              to: "/artisan/$id",
                              params: { id: item.guideId },
                            })
                          }
                          onMouseEnter={() =>
                            void preloadRoute({
                              to: "/artisan/$id",
                              params: { id: item.guideId },
                            })
                          }
                          className="flex w-full items-center gap-3 rounded-xl px-3 py-2 text-left hover:bg-raised"
                        >
                          <span className="inline-flex size-9 items-center justify-center rounded-full bg-primary text-sm font-bold text-primary-fg">
                            {item.guideName.slice(0, 1)}
                          </span>
                          <span className="min-w-0">
                            <span className="block truncate text-sm font-bold">{item.guideName}</span>
                            <span className="block truncate text-xs text-muted">Artisan / guide local</span>
                          </span>
                        </button>
                      ))}
                      {!suggestions.experienceSuggestions.length && !suggestions.artisans.length ? (
                        <p className="px-3 py-3 text-sm text-muted">Aucun résultat pour le moment.</p>
                      ) : null}
                    </div>
                  ) : null}
                </form>
              </div>
            ) : null}

            {/* Ligne 2 : recherche compacte (mobile) */}
            {!hideChrome ? (
              <div className="mx-auto w-full max-w-[1400px] pb-3 md:hidden">
                <Link
                  to="/explore"
                  search={{ q: "", city: null }}
                  className={cn(
                    "flex h-11 items-center gap-2 rounded-full border px-4 text-sm",
                    overlay
                      ? "border-white/30 bg-white/10 text-white/85 backdrop-blur-md"
                      : "border-border bg-surface text-faint shadow-[var(--shadow-border)]",
                  )}
                >
                  <Hi icon={Search01Icon} size={16} />
                  Rechercher une expérience…
                </Link>
              </div>
            ) : null}
          </header>

          <main className={cn("flex-1", hideChrome ? "pb-8" : "pb-28 lg:pb-12")}>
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
