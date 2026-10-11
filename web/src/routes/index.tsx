import { useEffect, useMemo, useRef, useState } from "react";
import { createFileRoute, Link } from "@tanstack/react-router";
import { ArrowRight01Icon } from "@/lib/hi";
import { Hi } from "@/lib/icons";
import { cn } from "@/lib/utils";
import { useYonwa, type YonwaState } from "@/lib/yonwa/store";
import { ExperienceCard } from "@/components/experience-card";
import { ExperienceMasonryCard } from "@/components/experience-masonry-card";
import { EventCard } from "@/components/event-card";
import { Reveal } from "@/components/reveal";
import { EventCardSkeleton, ExperienceCardSkeleton } from "@/components/skeleton";
import { ImmersiveGalleryModal } from "@/components/immersive-gallery";
import { Play } from "lucide-react";

export const Route = createFileRoute("/")({ component: Home });

/**
 * Hero slides built on the three background images shipped in /public.
 * They are isolated pictures (no text, no logo, no UI): every headline,
 * button and indicator below is real HTML rendered on top of them.
 * Slide 1 keeps the desktop default — yonwa-background-sculptural.
 */
const HERO_SLIDES = [
  {
    bg: "/yonwa-background-sculptural.png",
    eyebrow: "Yonwa · Bénin",
    line1: "Le Bénin",
    line2: "se raconte",
    accent: "en gestes",
    description:
      "Explorez les savoir-faire, rencontrez les artisans et réservez des expériences culturelles authentiques au cœur du Bénin.",
  },
  {
    bg: "/yonwa-background-golden-coast.png",
    eyebrow: "Artisans · Culture · Bénin",
    line1: "Des gestes",
    line2: "du Bénin",
    accent: "qui traversent les âges",
    description:
      "Potiers, tisserands, sculpteurs et chefs béninois partagent leur métier : choisissez une immersion près de chez eux et réservez en quelques secondes.",
  },
  {
    bg: "/yonwa-background-abstract-forms.png",
    eyebrow: "Réserver · Partager · Transmettre",
    line1: "Le meilleur",
    line2: "du Bénin",
    accent: "à vivre",
    description:
      "Des expériences béninoises sélectionnées avec soin, des séries d'artisans à regarder et une communauté qui grandit chaque jour.",
  },
] as const;

const SLIDE_TINT = "rgba(9, 9, 11, ";

function Home() {
  const interests = useYonwa((s: YonwaState) => s.interests);
  const city = useYonwa((s: YonwaState) => s.preferredCity);
  const experiences = useYonwa((s: YonwaState) => s.experiences);
  const events = useYonwa((s: YonwaState) => s.events);
  const catalogLoading = useYonwa((s: YonwaState) => s.catalogLoading);
  const [hero, setHero] = useState(0);
  // Démarre masqué : la première entrée du texte joue à l'ouverture de page.
  const [textOut, setTextOut] = useState(true);
  const [heroPaused, setHeroPaused] = useState(false);
  const [immersiveOpen, setImmersiveOpen] = useState(false);
  const swapRef = useRef<number | undefined>(undefined);

  const recommended = useMemo(() => {
    const scored = experiences.map((e) => {
      let s = 0;
      if (city !== "all" && e.city === city) s += 3;
      if (interests.includes(e.category)) s += 4;
      s += e.rating;
      return { e, s };
    }).sort((a, b) => b.s - a.s);
    return scored.map((x) => x.e);
  }, [experiences, interests, city]);

  const featured = recommended.slice(0, 3);
  const rest = recommended.slice(3);
  const discover = featured[hero] ?? featured[0];
  const slide = HERO_SLIDES[hero % HERO_SLIDES.length] ?? HERO_SLIDES[0];

  // Slide du texte du hero : le contenu sort en glissant à gauche, le
  // nouveau entre par la droite (fondu + glissé), pendant que l'image de
  // fond change en fondu.
  const slideTo = (next: number) => {
    if (next === hero) return;
    if (window.matchMedia("(prefers-reduced-motion: reduce)").matches) {
      setHero(next);
      return;
    }
    window.clearTimeout(swapRef.current);
    setTextOut(true);
    swapRef.current = window.setTimeout(() => {
      setHero(next);
      setTextOut(false);
    }, 320);
  };

  // Première entrée du texte dès le montage de la page.
  useEffect(() => {
    swapRef.current = window.setTimeout(() => setTextOut(false), 80);
    return () => window.clearTimeout(swapRef.current);
  }, []);

  // Gentle auto-rotation for the hero, paused on hover/focus and skipped
  // entirely for users who asked for reduced motion. L'intervalle est recréé
  // à chaque changement de diapo pour repartir d'un cycle complet.
  useEffect(() => {
    if (heroPaused) return;
    if (window.matchMedia("(prefers-reduced-motion: reduce)").matches) return;
    const timer = window.setInterval(() => {
      slideTo((hero + 1) % HERO_SLIDES.length);
    }, 7000);
    return () => window.clearInterval(timer);
    // slideTo ne dépend que de valeurs stables capturées ci-dessus.
    // eslint-disable-next-line react-hooks/exhaustive-deps
  }, [heroPaused, hero, textOut]);

  return (
    <>
      <section
        data-hero-section
        className="relative isolate h-[70vh] max-h-[820px] min-h-[560px] w-full overflow-hidden"
        onMouseEnter={() => setHeroPaused(true)}
        onMouseLeave={() => setHeroPaused(false)}
        onFocusCapture={() => setHeroPaused(true)}
        onBlurCapture={() => setHeroPaused(false)}
      >
        {/* Provided backgrounds, cross-faded. Never regenerated or filtered. */}
        {HERO_SLIDES.map((s, i) => (
          <div
            key={s.bg}
            aria-hidden={i !== hero}
            className="absolute inset-0 bg-cover bg-center transition-opacity duration-700 ease-out"
            style={{
              backgroundImage: `url('${s.bg}')`,
              opacity: i === hero ? 1 : 0,
            }}
          />
        ))}
        {/* Warm dark scrim, recentrée derrière le contenu centré. */}
        <div
          className="absolute inset-0"
          style={{
            backgroundImage: `radial-gradient(115% 88% at 50% 44%, ${SLIDE_TINT}0.80) 0%, ${SLIDE_TINT}0.48) 55%, ${SLIDE_TINT}0.12) 100%)`,
          }}
        />
        <div
          className="absolute inset-0"
          style={{
            backgroundImage: `linear-gradient(180deg, ${SLIDE_TINT}0.35) 0%, ${SLIDE_TINT}0) 28%, ${SLIDE_TINT}0) 66%, ${SLIDE_TINT}0.4) 100%)`,
          }}
        />

        <div className="relative z-10 flex h-full flex-col items-center justify-center px-5 pt-24 pb-12 text-center sm:px-8 md:px-12 lg:px-16">
          <div
            className={cn(
              "flex w-full flex-col items-center",
              textOut
                ? "-translate-x-7 opacity-0 transition-all duration-300 ease-out"
                : "hero-text-in",
            )}
          >
            <div className="flex items-center justify-center gap-3">
              <span className="hidden h-px w-14 bg-[#f3c565]/70 sm:block" />
              <span className="text-[10px] font-semibold tracking-[0.34em] text-[#f3c565] uppercase md:text-[11px]">
                {slide.eyebrow}
              </span>
              <span className="hidden h-px w-14 bg-[#f3c565]/70 sm:block" />
            </div>

            <h1 className="font-cardot mt-4 text-5xl leading-[0.95] font-semibold text-white sm:text-6xl md:text-7xl lg:text-[82px]">
              {slide.line1}
              <br />
              {slide.line2}
              <br />
              <span className="text-[#f3c565] italic">{slide.accent}</span>
            </h1>

            <p className="mx-auto mt-5 max-w-md text-sm leading-relaxed text-white/75 md:text-base">
              {slide.description}
            </p>
          </div>

          <div className="mt-7 flex flex-wrap items-center justify-center gap-3">
            {discover ? (
              <Link
                to="/experience/$id"
                params={{ id: discover.id }}
                className="group inline-flex h-12 items-center gap-2 rounded-full bg-[#f3c565] px-7 text-sm font-semibold text-navy transition hover:bg-[#f7d284]"
              >
                Découvrir
                <Hi
                  icon={ArrowRight01Icon}
                  size={16}
                  className="transition-transform group-hover:translate-x-0.5"
                />
              </Link>
            ) : (
              <Link
                to="/explore"
                className="group inline-flex h-12 items-center gap-2 rounded-full bg-[#f3c565] px-7 text-sm font-semibold text-navy transition hover:bg-[#f7d284]"
              >
                Découvrir
                <Hi
                  icon={ArrowRight01Icon}
                  size={16}
                  className="transition-transform group-hover:translate-x-0.5"
                />
              </Link>
            )}
            <Link
              to="/explore"
              className="inline-flex h-12 items-center gap-2 rounded-full border border-white/45 px-6 text-sm font-medium text-white backdrop-blur-sm transition hover:bg-white/10"
            >
              Tout explorer
              <Hi icon={ArrowRight01Icon} size={16} />
            </Link>
          </div>

          <div className="mt-8 flex items-center justify-center gap-2">
            {HERO_SLIDES.map((s, i) => (
              <button
                key={s.bg}
                type="button"
                aria-label={`Diapositive ${i + 1} : ${s.line1} ${s.line2} ${s.accent}`}
                aria-current={i === hero}
                onClick={() => slideTo(i)}
                className={cn(
                  "h-1.5 rounded-full transition-all duration-300",
                  i === hero
                    ? "w-10 bg-[#f3c565]"
                    : "w-3 bg-white/40 hover:bg-white/70",
                )}
              />
            ))}
          </div>
        </div>

        <div className="pointer-events-none absolute right-6 bottom-8 hidden items-center gap-4 lg:flex">
          <span className="h-px w-16 bg-[#f3c565]" />
          <p className="text-right text-[10px] leading-[1.9] font-medium tracking-[0.28em] text-white/85 uppercase">
            Des racines
            <br />
            Des rencontres
            <br />
            Des horizons
          </p>
        </div>
      </section>

      <div className="px-4 pt-6 md:px-8 md:pt-8">
        {/* First section under the hero: personalised recommendations */}
        <section className="mt-4">
          <Reveal>
            <div className="flex items-end justify-between">
              <h2 className="font-display text-2xl font-medium md:text-3xl">
                Recommandé pour toi
              </h2>
              <Link
                to="/explore"
                className="inline-flex items-center gap-1 text-sm font-medium text-primary"
              >
                Voir plus
                <Hi icon={ArrowRight01Icon} size={14} />
              </Link>
            </div>
          </Reveal>
          <Reveal delay={80}>
            <div className="mt-5 hidden grid-cols-12 gap-4 lg:grid">
              {catalogLoading ? (
                <>
                  <div className="col-span-7">
                    <ExperienceCardSkeleton featured />
                  </div>
                  <div className="col-span-5 grid gap-4">
                    <ExperienceCardSkeleton />
                    <ExperienceCardSkeleton />
                  </div>
                </>
              ) : (
                <>
                  {featured[0] ? (
                    <div className="col-span-7">
                      <ExperienceCard experience={featured[0]} featured />
                    </div>
                  ) : null}
                  <div className="col-span-5 grid gap-4">
                    {featured.slice(1, 3).map((e) => (
                      <ExperienceCard key={e.id} experience={e} />
                    ))}
                  </div>
                </>
              )}
            </div>
          </Reveal>
          <Reveal delay={120}>
            {/* Tablet layout (>= sm, < lg) : grille existante inchangée */}
            <div className="mt-5 hidden gap-4 sm:grid sm:grid-cols-2 lg:hidden">
              {catalogLoading
                ? Array.from({ length: 4 }).map((_, i) => (
                    <ExperienceCardSkeleton key={`sk-m-${i}`} />
                  ))
                : recommended.slice(0, 6).map((e) => (
                    <ExperienceCard key={e.id} experience={e} />
                  ))}
            </div>

            {/* Mobile layout (< sm) : Grille Masonry 2 colonnes avec décalage vertical de 80px */}
            <div className="mt-5 flex items-start gap-3 sm:hidden">
              {catalogLoading ? (
                <>
                  <div className="flex-1 space-y-3">
                    <ExperienceCardSkeleton />
                    <ExperienceCardSkeleton />
                  </div>
                  <div className="flex-1 space-y-3 pt-20">
                    <ExperienceCardSkeleton />
                    <ExperienceCardSkeleton />
                  </div>
                </>
              ) : (
                <>
                  <div className="flex-1 space-y-4">
                    {recommended
                      .slice(0, 6)
                      .filter((_, i) => i % 2 === 0)
                      .map((e) => (
                        <ExperienceMasonryCard key={e.id} experience={e} />
                      ))}
                  </div>
                  <div className="flex-1 space-y-4 pt-20">
                    {recommended
                      .slice(0, 6)
                      .filter((_, i) => i % 2 !== 0)
                      .map((e) => (
                        <ExperienceMasonryCard key={e.id} experience={e} />
                      ))}
                  </div>
                </>
              )}
            </div>
          </Reveal>
          <Reveal delay={160}>
            <div className="mt-4 hidden grid-cols-3 gap-4 lg:grid">
              {catalogLoading
                ? Array.from({ length: 6 }).map((_, i) => (
                    <ExperienceCardSkeleton key={`sk-r-${i}`} />
                  ))
                : rest.slice(0, 6).map((e) => (
                    <ExperienceCard key={e.id} experience={e} />
                  ))}
            </div>
          </Reveal>
        </section>

        {/* Banner Séries Immersives */}
        <section className="mt-12">
          <Reveal>
            <div
              onClick={() => setImmersiveOpen(true)}
              className="group relative cursor-pointer overflow-hidden rounded-3xl border border-amber-500/30 bg-gradient-to-r from-amber-500/10 via-surface to-raised p-6 shadow-md transition hover:scale-[1.01]"
            >
            <div className="flex items-center justify-between">
              <div className="flex items-center gap-4">
                <div className="flex h-12 w-12 items-center justify-center rounded-2xl bg-amber-400 text-black shadow-md">
                  <Play className="h-6 w-6 fill-black" />
                </div>
                <div>
                  <div className="flex items-center gap-2">
                    <h3 className="font-display text-lg font-bold">Séries & Galeries Immersives</h3>
                    <span className="rounded-full bg-amber-400 px-2 py-0.5 text-[10px] font-extrabold text-black">
                      NOUVEAU
                    </span>
                  </div>
                  <p className="text-xs text-muted">
                    Vidéos, photos, réagissez, commentez et téléchargez les démonstrations d'artisans
                  </p>
                </div>
              </div>
              <button className="hidden rounded-full bg-fg px-5 py-2 text-xs font-bold text-bg sm:block">
                Lancer l'expérience →
              </button>
            </div>
          </div>
          </Reveal>
        </section>

        {immersiveOpen && <ImmersiveGalleryModal onClose={() => setImmersiveOpen(false)} />}

        <section className="mt-10 mb-4">
          <Reveal>
            <div className="flex items-end justify-between">
              <h2 className="font-display text-2xl font-medium md:text-3xl">
                Événements clés
              </h2>
            </div>
          </Reveal>
          <Reveal delay={80}>
            <div className="mt-4 grid gap-3.5 sm:grid-cols-2 xl:grid-cols-3">
              {catalogLoading
                ? Array.from({ length: 3 }).map((_, i) => (
                    <EventCardSkeleton key={`sk-e-${i}`} />
                  ))
                : events.map((ev) => (
                    <EventCard key={ev.id} event={ev} />
                  ))}
            </div>
          </Reveal>
        </section>
      </div>
    </>
  );
}
