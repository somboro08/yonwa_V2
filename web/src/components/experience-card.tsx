import { Link } from "@tanstack/react-router";
import { FavouriteIcon, StarIcon } from "@/lib/hi";
import { Hi } from "@/lib/icons";
import { formatFcfa } from "@/lib/yonwa/format";
import { CATEGORY_META } from "@/lib/yonwa/types";
import type { Experience } from "@/lib/yonwa/types";
import { cn } from "@/lib/utils";
import { useYonwa, type YonwaState } from "@/lib/yonwa/store";

/**
 * Carte expérience façon carte d'info (MSN) : image en haut aux coins
 * arrondis, ligne de source grise, titre gras et droit, rangée méta
 * (note · prix). Épurée : pas de dégradé, pas de badge sur l'image.
 */
export function ExperienceCard({
  experience,
  featured = false,
  className,
}: {
  experience: Experience;
  featured?: boolean;
  className?: string;
}) {
  const fav = useYonwa((s: YonwaState) => s.favorites.includes(experience.id));
  const toggle = useYonwa((s: YonwaState) => s.toggleFavorite);
  const source = `${CATEGORY_META[experience.category]?.label ?? experience.category} · ${experience.city}`;

  return (
    <Link
      to="/experience/$id"
      params={{ id: experience.id }}
      // Prefetch au survol : la fiche est deja en cache au moment du clic,
      // la navigation est donc instantanee (sinon 2-3 s d'attente Supabase).
      preload="intent"
      preloadDelay={120}
      className={cn(
        "group flex flex-col overflow-hidden rounded-md bg-surface text-left shadow-[var(--shadow-border)] transition-shadow hover:shadow-[var(--shadow-border-hover)]",
        className,
      )}
    >
      <div className={cn("relative w-full overflow-hidden", featured ? "aspect-[16/9]" : "aspect-[16/10]")}>
        <img
          src={experience.images[0]}
          alt=""
          className="size-full object-cover transition-transform duration-500 ease-[cubic-bezier(0.22,1,0.36,1)] group-hover:scale-[1.03]"
        />
        <button
          type="button"
          aria-label={fav ? "Retirer des favoris" : "Ajouter aux favoris"}
          onClick={(e) => {
            e.preventDefault();
            e.stopPropagation();
            toggle(experience.id);
          }}
          className="absolute top-2.5 right-2.5 inline-flex size-9 items-center justify-center rounded-full bg-white/95 text-navy shadow-sm transition-transform hover:scale-105"
        >
          <Hi
            icon={FavouriteIcon}
            size={17}
            className={fav ? "fill-primary text-primary" : ""}
          />
        </button>
      </div>

      <div className={cn("flex flex-1 flex-col", featured ? "p-5" : "p-4")}>
        <p className="truncate text-xs text-muted">{source}</p>
        <p
          className={cn(
            "mt-1 line-clamp-2 leading-snug font-bold text-fg",
            featured ? "text-xl" : "text-[17px]",
          )}
        >
          {experience.title}
        </p>
        <div className="mt-2.5 flex items-center gap-2 text-[13px] text-muted">
          <span className="inline-flex items-center gap-1 font-bold text-fg">
            <Hi icon={StarIcon} size={13} className="fill-primary text-primary" />
            <span className="tabular-nums">{experience.rating.toFixed(1).replace(".", ",")}</span>
          </span>
          <span aria-hidden>·</span>
          <span className="tabular-nums">{formatFcfa(experience.priceFcfa)}</span>
          <span aria-hidden>·</span>
          <span className="truncate">{experience.guideName}</span>
        </div>
      </div>
    </Link>
  );
}

export function ExperienceRow({ experience }: { experience: Experience }) {
  return (
    <Link
      to="/experience/$id"
      params={{ id: experience.id }}
      preload="intent"
      preloadDelay={120}
      className="flex gap-3.5 rounded-2xl p-1.5 pr-3 transition-colors hover:bg-raised"
    >
      <img
        src={experience.images[0]}
        alt=""
        className="size-[88px] shrink-0 rounded-[18px] object-cover"
      />
      <div className="min-w-0 flex-1 py-1">
        <p className="truncate font-bold text-fg">{experience.title}</p>
        <p className="mt-0.5 truncate text-sm text-muted">{experience.tagline}</p>
        <p className="mt-2 text-xs font-bold text-fg tabular-nums">
          {experience.city} · {formatFcfa(experience.priceFcfa)}
        </p>
      </div>
    </Link>
  );
}
