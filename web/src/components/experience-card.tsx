import { Link } from "@tanstack/react-router";
import { FavouriteIcon, Location01Icon, StarIcon } from "@/lib/hi";
import { Hi } from "@/lib/icons";
import { formatFcfa } from "@/lib/yonwa/format";
import type { Experience } from "@/lib/yonwa/types";
import { CategoryBadge } from "@/components/ui/badge";
import { cn } from "@/lib/utils";
import { useYonwa, type YonwaState } from "@/lib/yonwa/store";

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

  return (
    <Link
      to="/experience/$id"
      params={{ id: experience.id }}
      className={cn(
        "group relative block overflow-hidden rounded-[28px] bg-raised text-left",
        featured ? "min-h-[420px] md:min-h-[520px]" : "min-h-[280px]",
        className,
      )}
    >
      <img
        src={experience.images[0]}
        alt=""
        className="absolute inset-0 size-full object-cover transition-transform duration-500 ease-[cubic-bezier(0.22,1,0.36,1)] group-hover:scale-[1.04]"
      />
      <div className="absolute inset-0 bg-linear-to-t from-navy/80 via-navy/20 to-transparent" />
      <div className="absolute inset-0 rounded-[28px] ring-1 ring-white/10 ring-inset" />

      <div className="absolute top-3.5 left-3.5 flex items-center gap-2">
        <CategoryBadge category={experience.category} city={experience.city} />
      </div>
      <button
        type="button"
        aria-label={fav ? "Retirer des favoris" : "Ajouter aux favoris"}
        onClick={(e) => {
          e.preventDefault();
          e.stopPropagation();
          toggle(experience.id);
        }}
        className="absolute top-3.5 right-3.5 inline-flex size-10 items-center justify-center rounded-full bg-navy/35 text-white backdrop-blur-sm"
      >
        <Hi
          icon={FavouriteIcon}
          size={18}
          className={fav ? "fill-primary text-primary" : ""}
        />
      </button>

      <div className="absolute inset-x-0 bottom-0 p-5">
        <p className="font-display text-xl leading-snug font-medium tracking-tight text-white md:text-2xl">
          {experience.title}
        </p>
        <p className="mt-1 line-clamp-1 text-sm text-white/80">
          {experience.tagline}
        </p>
        <div className="mt-3 flex items-center gap-3 text-[12px] font-medium text-white/90">
          <span className="inline-flex items-center gap-1">
            <Hi icon={StarIcon} size={13} />
            <span className="tabular-nums">{experience.rating.toFixed(1)}</span>
          </span>
          <span className="inline-flex items-center gap-1">
            <Hi icon={Location01Icon} size={13} />
            {experience.guideName}
          </span>
          <span className="ml-auto tabular-nums">{formatFcfa(experience.priceFcfa)}</span>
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
      className="flex gap-3.5 rounded-2xl p-1.5 pr-3 transition-colors hover:bg-raised"
    >
      <img
        src={experience.images[0]}
        alt=""
        className="size-[88px] shrink-0 rounded-[18px] object-cover"
      />
      <div className="min-w-0 flex-1 py-1">
        <p className="truncate font-medium text-fg">{experience.title}</p>
        <p className="mt-0.5 truncate text-sm text-muted">{experience.tagline}</p>
        <p className="mt-2 text-xs font-medium text-fg tabular-nums">
          {experience.city} · {formatFcfa(experience.priceFcfa)}
        </p>
      </div>
    </Link>
  );
}
