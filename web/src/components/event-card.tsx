import { Link } from "@tanstack/react-router";
import { Calendar03Icon } from "@/lib/hi";
import { Hi } from "@/lib/icons";
import { formatDate } from "@/lib/yonwa/format";
import type { EventItem } from "@/lib/yonwa/types";

export function EventCard({ event }: { event: EventItem }) {
  return (
    <Link
      to="/event/$id"
      params={{ id: event.id }}
      className="group relative block h-[220px] w-full overflow-hidden rounded-[24px] md:h-[240px]"
    >
      <img
        src={event.posterUrl}
        alt=""
        className="absolute inset-0 size-full object-cover transition-transform duration-500 group-hover:scale-[1.04]"
      />
      <div className="absolute inset-0 bg-linear-to-t from-navy/85 via-navy/25 to-transparent" />
      <div className="absolute inset-0 rounded-[24px] ring-1 ring-white/10 ring-inset" />
      <div className="absolute inset-x-0 bottom-0 p-4">
        <p className="inline-flex items-center gap-1.5 text-[11px] font-medium tracking-wide text-white/80 uppercase">
          <Hi icon={Calendar03Icon} size={12} />
          {formatDate(event.eventDate, "d MMM")}
        </p>
        <p className="mt-1 font-display text-lg leading-snug font-medium text-white">
          {event.title}
        </p>
        <p className="mt-0.5 text-xs text-white/75">{event.city}</p>
      </div>
    </Link>
  );
}
