import { useEffect, useMemo, useState } from "react";
import { createFileRoute, Link } from "@tanstack/react-router";
import { ArrowRight01Icon } from "@/lib/hi";
import { Hi } from "@/lib/icons";
import { useYonwa, type YonwaState } from "@/lib/yonwa/store";
import { ExperienceCard } from "@/components/experience-card";
import { ExperienceMasonryCard } from "@/components/experience-masonry-card";
import { ArtisanFeed } from "@/components/artisan-feed";
import { EventCard } from "@/components/event-card";
import { Reveal } from "@/components/reveal";
import { EventCardSkeleton, ExperienceCardSkeleton } from "@/components/skeleton";

export const Route = createFileRoute("/")({
  head: () => ({
    meta: [
      { title: "Yonwa — Vivez le Bénin à travers ses cultures" },
      {
        name: "description",
        content:
          "Rencontrez les artisans, guides et créateurs du Bénin. Explorez leurs savoir-faire et réservez une expérience culturelle authentique avec Yonwa.",
      },
      {
        property: "og:title",
        content: "Yonwa — Vivez le Bénin à travers ses cultures",
      },
    ],
    links: [
      { rel: "canonical", href: "https://yonwa.korogone.site/" },
      {
        rel: "preload",
        as: "image",
        href: "/yonwa-background-sculptural.webp",
      },
    ],
  }),
  component: Home,
});

/**
 * Hero slides built on the three background images shipped in /public.
 * They are isolated pictures (no text, no logo, no UI): every headline,
 * button and indicator below is real HTML rendered on top of them.
 * Slide 1 keeps the desktop default — yonwa-background-sculptural.
 */
const HERO_SLIDES = [
  {
    bg: "/yonwa-background-sculptural.webp",
    eyebrow: "Yonwa · Bénin",
    line1: "Le Bénin",
    line2: "se raconte",
    accent: "en gestes",
    description:
      "Explorez les savoir-faire, rencontrez les artisans et réservez des expériences culturelles authentiques au cœur du Bénin.",
  },
  {
    bg: "/yonwa-background-golden-coast.webp",
    eyebrow: "Artisans · Culture · Bénin",
    line1: "Des gestes",
    line2: "du Bénin",
    accent: "qui traversent les âges",
    description:
      "Potiers, tisserands, sculpteurs et chefs béninois partagent leur métier : choisissez une immersion près de chez eux et réservez en quelques secondes.",
  },
  {
    bg: "/yonwa-background-abstract-forms.webp",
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
  const [heroPaused, setHeroPaused] = useState(false);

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

  // Rotation douce des fonds du hero, en pause au survol/focus et
  // désactivée pour les utilisateurs en reduced motion.
  useEffect(() => {
    if (heroPaused) return;
    if (window.matchMedia("(prefers-reduced-motion: reduce)").matches) return;
    const timer = window.setInterval(() => {
      setHero((current) => (current + 1) % HERO_SLIDES.length);
    }, 7000);
    return () => window.clearInterval(timer);
  }, [heroPaused]);

  return (
    <>
      <section
        data-hero-section
        className="relative isolate h-[21vh] max-h-[250px] min-h-[190px] w-full overflow-hidden"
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
              backgroundImage: i === hero ? `url('${s.bg}')` : undefined,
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

        {/* Boutons juste sous la barre de recherche du header. */}
        <div className="relative z-10 flex h-full flex-col items-center justify-end px-5 pt-[140px] pb-4 sm:px-8">
          <div className="flex flex-wrap items-center justify-center gap-2.5">
            {discover ? (
              <Link
                to="/experience/$id"
                params={{ id: discover.id }}
                className="group inline-flex h-10 items-center gap-2 rounded-full bg-[#f3c565] px-6 text-[13px] font-semibold text-navy transition hover:bg-[#f7d284]"
              >
                Découvrir
                <Hi
                  icon={ArrowRight01Icon}
                  size={15}
                  className="transition-transform group-hover:translate-x-0.5"
                />
              </Link>
            ) : (
              <Link
                to="/explore"
                className="group inline-flex h-10 items-center gap-2 rounded-full bg-[#f3c565] px-6 text-[13px] font-semibold text-navy transition hover:bg-[#f7d284]"
              >
                Découvrir
                <Hi
                  icon={ArrowRight01Icon}
                  size={15}
                  className="transition-transform group-hover:translate-x-0.5"
                />
              </Link>
            )}
            <Link
              to="/explore"
              className="inline-flex h-10 items-center gap-2 rounded-full border border-white/45 px-5 text-[13px] font-medium text-white backdrop-blur-sm transition hover:bg-white/10"
            >
              Tout explorer
              <Hi icon={ArrowRight01Icon} size={15} />
            </Link>
          </div>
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
            <div className="mt-5 hidden gap-4 sm:grid sm:grid-cols-3 lg:hidden">
              {catalogLoading
                ? Array.from({ length: 3 }).map((_, i) => (
                    <ExperienceCardSkeleton key={`sk-t-${i}`} />
                  ))
                : recommended.slice(0, 6).map((e) => (
                    <ExperienceCard key={e.id} experience={e} />
                  ))}
            </div>
            <div className="mt-5 hidden gap-4 lg:grid lg:grid-cols-4">
              {catalogLoading ? (
                <>
                  {Array.from({ length: 4 }).map((_, i) => (
                    <ExperienceCardSkeleton key={`sk-d-${i}`} />
                  ))}
                </>
              ) : (
                <>
                  {recommended.slice(0, 4).map((e) => (
                    <ExperienceCard key={e.id} experience={e} />
                  ))}
                </>
              )}
            </div>
          </Reveal>
          <Reveal delay={120}>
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
            <div className="mt-4 hidden gap-4 sm:grid sm:grid-cols-3 lg:grid-cols-4">
              {catalogLoading
                ? Array.from({ length: 8 }).map((_, i) => (
                    <ExperienceCardSkeleton key={`sk-r-${i}`} />
                  ))
                : rest.slice(0, 8).map((e) => (
                    <ExperienceCard key={e.id} experience={e} />
                  ))}
            </div>
          </Reveal>
        </section>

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

        {/* Les créations apparaissent après les événements pour prolonger la découverte. */}
        <ArtisanFeed />
      </div>
    </>
  );
}
