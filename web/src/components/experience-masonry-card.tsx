import { Link } from "@tanstack/react-router";
import { FavouriteIcon, StarIcon } from "@/lib/hi";
import { Hi } from "@/lib/icons";
import { formatFcfa } from "@/lib/yonwa/format";
import { CATEGORY_META } from "@/lib/yonwa/types";
import type { Experience } from "@/lib/yonwa/types";
import { cn } from "@/lib/utils";
import { useYonwa, type YonwaState } from "@/lib/yonwa/store";

/**
 * Version mobile de la carte MSN : image en haut, ligne de source grise,
 * titre gras et droit, note + prix. Toute la carte mène au détail.
 */
export function ExperienceMasonryCard({
  experience,
  className,
}: {
  experience: Experience;
  className?: string;
}) {
  const fav = useYonwa((s: YonwaState) => s.favorites.includes(experience.id));
  const toggle = useYonwa((s: YonwaState) => s.toggleFavorite);

  return (
    <Link
      to="/experience/$id"
      params={{ id: experience.id }}
      preload="intent"
      preloadDelay={120}
      className={cn(
        "group flex flex-col overflow-hidden rounded-md bg-surface text-left shadow-[var(--shadow-border)]",
        className,
      )}
    >
      <div className="relative h-[145px] w-full overflow-hidden">
        <img
          src={experience.images[0]}
          alt={experience.title}
          className="size-full object-cover transition-transform duration-300 group-hover:scale-105"
        />
        <button
          type="button"
          aria-label={fav ? "Retirer des favoris" : "Ajouter aux favoris"}
          onClick={(e) => {
            e.preventDefault();
            e.stopPropagation();
            toggle(experience.id);
          }}
          className="absolute top-2 right-2 inline-flex size-8 items-center justify-center rounded-full bg-white/95 text-navy shadow-sm"
        >
          <Hi
            icon={FavouriteIcon}
            size={15}
            className={fav ? "fill-primary text-primary" : ""}
          />
        </button>
      </div>

      <div className="flex flex-1 flex-col p-3">
        <p className="truncate text-[11px] text-muted">
          {CATEGORY_META[experience.category]?.label ?? experience.category} · {experience.city}
        </p>
        <p className="mt-0.5 line-clamp-2 min-h-[36px] text-[13.5px] leading-tight font-bold text-fg">
          {experience.title}
        </p>
        <div className="mt-1.5 flex items-center gap-1.5 text-[11.5px] text-muted">
          <span className="inline-flex items-center gap-1 font-bold text-fg">
            <Hi icon={StarIcon} size={12} className="fill-primary text-primary" />
            <span className="tabular-nums">{experience.rating.toFixed(1).replace(".", ",")}</span>
          </span>
          <span aria-hidden>·</span>
          <span className="tabular-nums">{formatFcfa(experience.priceFcfa)}</span>
        </div>
      </div>
    </Link>
  );
}
