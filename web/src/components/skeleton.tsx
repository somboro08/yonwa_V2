import { cn } from "@/lib/utils";

/** Squelette d'une carte expérience — mêmes proportions que ExperienceCard. */
export function ExperienceCardSkeleton({
  featured = false,
}: {
  featured?: boolean;
}) {
  return (
    <div
      aria-hidden
      className={cn(
        "relative overflow-hidden rounded-[28px] bg-raised ring-1 ring-border",
        featured ? "min-h-[420px] md:min-h-[520px]" : "min-h-[280px]",
      )}
    >
      <div className="absolute inset-0 animate-pulse bg-linear-to-br from-border via-raised to-border/50" />
      <div className="absolute top-3.5 left-3.5 h-6 w-24 animate-pulse rounded-full bg-border" />
      <div className="absolute inset-x-0 bottom-0 p-5">
        <div className="h-4 w-3/5 animate-pulse rounded-full bg-border" />
        <div className="mt-2 h-3 w-2/5 animate-pulse rounded-full bg-border" />
      </div>
    </div>
  );
}

/** Squelette d'une carte événement — mêmes proportions que EventCard. */
export function EventCardSkeleton() {
  return (
    <div
      aria-hidden
      className="relative h-[220px] w-full overflow-hidden rounded-[24px] bg-raised ring-1 ring-border md:h-[240px]"
    >
      <div className="absolute inset-0 animate-pulse bg-linear-to-br from-border via-raised to-border/50" />
      <div className="absolute inset-x-0 bottom-0 p-4">
        <div className="h-3 w-20 animate-pulse rounded-full bg-border" />
        <div className="mt-2 h-4 w-3/5 animate-pulse rounded-full bg-border" />
        <div className="mt-2 h-3 w-1/3 animate-pulse rounded-full bg-border" />
      </div>
    </div>
  );
}
