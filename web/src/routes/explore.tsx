import { useEffect, useMemo, useState } from "react";
import { createFileRoute } from "@tanstack/react-router";
import { Location01Icon, Search01Icon } from "@/lib/hi";
import { Hi } from "@/lib/icons";
import { CITIES, CATEGORY_META, type Category, type City } from "@/lib/yonwa/types";
import { ExperienceCard } from "@/components/experience-card";
import { BeninMap } from "@/components/benin-map";
import { cn } from "@/lib/utils";
import { useYonwa, type YonwaState } from "@/lib/yonwa/store";

export const Route = createFileRoute("/explore")({
  head: () => ({
    meta: [
      { title: "Explorer les expériences culturelles du Bénin | Yonwa" },
      {
        name: "description",
        content:
          "Trouvez une immersion culturelle au Bénin : artisanat, gastronomie, danse et patrimoine, proposées par des guides et artisans locaux.",
      },
      { property: "og:title", content: "Explorer le Bénin | Yonwa" },
    ],
    links: [
      { rel: "canonical", href: "https://yonwa.korogone.site/explore" },
    ],
  }),
  validateSearch: (search: Record<string, unknown>): { q?: string; city?: string | null } => ({
    q: typeof search.q === "string" ? search.q : undefined,
    city:
      typeof search.city === "string" && (CITIES as string[]).includes(search.city)
        ? search.city
        : undefined,
  }),
  component: Explore,
});

const CATS = Object.entries(CATEGORY_META) as [Category, { label: string }][];

function Explore() {
  const search = Route.useSearch();
  const [q, setQ] = useState(search.q ?? "");
  const [city, setCity] = useState<string | null>(search.city ?? null);
  const [cat, setCat] = useState<Category | null>(null);
  const [map, setMap] = useState(false);
  const experiences = useYonwa((s: YonwaState) => s.experiences);

  // Quand le header relance une recherche alors qu'on est déjà sur Explorer.
  useEffect(() => {
    setQ(search.q ?? "");
    setCity(search.city ?? null);
  }, [search.q, search.city]);

  const list = useMemo(() => {
    const n = q.trim().toLowerCase();
    return experiences.filter((e) => {
      if (city && e.city !== city) return false;
      if (cat && e.category !== cat) return false;
      if (!n) return true;
      return `${e.title} ${e.tagline} ${e.city} ${e.guideName}`.toLowerCase().includes(n);
    });
  }, [experiences, q, city, cat]);

  return (
    <div className="px-4 pt-5 md:px-8 md:pt-8">
      <h1 className="font-display text-3xl font-medium md:text-4xl">Explorer</h1>
      <p className="mt-1 text-sm text-muted">
        Douze immersions. Cinq villes. Un pays à lire de près.
      </p>

      <div className="mt-5 flex items-center gap-2 rounded-full bg-surface px-4 shadow-[var(--shadow-border)]">
        <Hi icon={Search01Icon} size={16} className="text-faint" />
        <input
          value={q}
          onChange={(e) => setQ(e.target.value)}
          placeholder="Danse, Ganvié, pagne…"
          className="h-12 flex-1 bg-transparent text-sm outline-none placeholder:text-faint"
        />
        <button
          type="button"
          onClick={() => setMap((v) => !v)}
          className={cn(
            "inline-flex h-9 items-center justify-center gap-1.5 rounded-full px-2.5",
            map ? "bg-fg text-bg" : "text-muted",
          )}
          aria-label={map ? "Masquer la carte" : "Afficher la carte"}
          title={map ? "Masquer la carte" : "Afficher la carte"}
        >
          <Hi icon={Location01Icon} size={16} />
          <span className="hidden text-xs font-medium sm:inline">Carte</span>
        </button>
      </div>

      <div className="mt-4 flex gap-2 overflow-x-auto pb-1 [-ms-overflow-style:none] [scrollbar-width:none] [&::-webkit-scrollbar]:hidden">
        <Chip on={() => setCity(null)} active={!city} label="Toutes les villes" />
        {CITIES.map((c) => (
          <Chip
            key={c}
            on={() => setCity(city === c ? null : c)}
            active={city === c}
            label={c}
          />
        ))}
      </div>
      <div className="mt-2 flex gap-2 overflow-x-auto pb-1 [-ms-overflow-style:none] [scrollbar-width:none] [&::-webkit-scrollbar]:hidden">
        <Chip on={() => setCat(null)} active={!cat} label="Toutes" />
        {CATS.map(([k, v]) => (
          <Chip
            key={k}
            on={() => setCat(cat === k ? null : k)}
            active={cat === k}
            label={v.label}
          />
        ))}
      </div>

      {map ? (
        <div className="mt-6">
          <BeninMap
            experiences={experiences}
            activeCity={city}
            onCity={(c) => setCity(c as City)}
          />
        </div>
      ) : null}

      <p className="mt-6 text-xs font-medium tracking-wide text-muted uppercase tabular-nums">
        {list.length} expérience{list.length > 1 ? "s" : ""}
      </p>
      <div className="mt-3 grid gap-4 sm:grid-cols-2 lg:grid-cols-3 2xl:grid-cols-4">
        {list.map((e) => (
          <ExperienceCard key={e.id} experience={e} />
        ))}
      </div>
      {list.length === 0 ? (
        <p className="mt-10 text-center text-sm text-muted">
          Rien pour ces filtres. Essaie une autre ville ou un autre mot.
        </p>
      ) : null}
    </div>
  );
}

function Chip({
  label,
  active,
  on,
}: {
  label: string;
  active: boolean;
  on: () => void;
}) {
  return (
    <button
      type="button"
      onClick={on}
      className={cn(
        "shrink-0 rounded-full px-3.5 py-2 text-sm font-medium",
        active ? "bg-fg text-bg" : "bg-surface text-fg shadow-[var(--shadow-border)]",
      )}
    >
      {label}
    </button>
  );
}
