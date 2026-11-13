import { Link } from "@tanstack/react-router";
import { Calendar03Icon } from "@/lib/hi";
import { Hi } from "@/lib/icons";
import { formatDate } from "@/lib/yonwa/format";
import type { EventItem } from "@/lib/yonwa/types";

/**
 * Carte événement au même format MSN : affiche en haut, ligne de date
 * grise, titre gras et droit, ville en dessous.
 */
export function EventCard({ event }: { event: EventItem }) {
  return (
    <Link
      to="/event/$id"
      params={{ id: event.id }}
      preload="intent"
      preloadDelay={120}
      className="group flex flex-col overflow-hidden rounded-md bg-surface text-left shadow-[var(--shadow-border)] transition-shadow hover:shadow-[var(--shadow-border-hover)]"
    >
      <div className="relative aspect-[16/10] w-full overflow-hidden">
        <img
          src={event.posterUrl}
          alt=""
          className="size-full object-cover transition-transform duration-500 group-hover:scale-[1.03]"
        />
      </div>
      <div className="flex flex-1 flex-col p-4">
        <p className="inline-flex items-center gap-1.5 text-xs text-muted">
          <Hi icon={Calendar03Icon} size={13} />
          {formatDate(event.eventDate, "d MMM")} · {event.city}
        </p>
        <p className="mt-1 line-clamp-2 text-[17px] leading-snug font-bold text-fg">
          {event.title}
        </p>
      </div>
    </Link>
  );
}
