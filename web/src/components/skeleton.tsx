import { cn } from "@/lib/utils";

/** Full-screen Yonwa loader shown while the home catalogue is loading. */
export function InitialLoadingOverlay() {
  return (
    <div
      className="fixed inset-0 z-[60] grid place-items-center bg-[#fffaf2] px-6 text-[#20242d]"
      role="status"
      aria-live="polite"
      aria-label="Chargement des expériences Yonwa"
    >
      <div className="flex flex-col items-center text-center">
        <img src="/yonwa.png" alt="Logo Yonwa" className="size-24 rounded-[28px] object-cover shadow-[0_12px_36px_rgba(239,142,14,0.16)]" />
        <p className="mt-5 font-display text-5xl font-bold tracking-[0.12em] sm:text-6xl">YONWA</p>
        <p className="mt-2 text-sm font-medium text-[#727784]">Expériences culturelles du Bénin</p>
        <div className="relative mt-12 grid size-16 place-items-center" aria-hidden="true">
          <span className="absolute inset-0 animate-ping rounded-full border border-[#ef8e0e]/35 [animation-duration:2s]" />
          <span className="absolute inset-2 rounded-full border-2 border-[#ef8e0e]/20" />
          <span className="absolute inset-2 animate-spin rounded-full border-2 border-transparent border-t-[#ef8e0e] [animation-duration:1.1s]" />
          <span className="size-2.5 animate-pulse rounded-full bg-[#ef8e0e]" />
        </div>
        <p className="sr-only">Nous chargeons les expériences pour toi…</p>
      </div>
    </div>
  );
}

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

/** Bloc generique : rectangle anime servant deFilled squelette. */
function Bar({ className }: { className?: string }) {
  return <div className={cn("animate-pulse rounded-full bg-border", className)} />;
}

/**
 * Squelette de la fiche experience (`/experience/$id`).
 * Reproduit les blocs de la page reelle (visuel, titre, metas, sections)
 * pour que la mise en page ne saute pas quand les donnees arrivent.
 */
export function ExperienceDetailSkeleton() {
  return (
    <div aria-hidden className="animate-pulse">
      {/* Mobile : visuel puis contenu */}
      <div className="lg:hidden">
        <div className="h-[42vh] min-h-[280px] w-full bg-raised md:h-[52vh]" />
        <div className="mx-auto max-w-3xl px-4 pb-28 md:px-8">
          <Bar className="mt-4 h-8 w-4/5" />
          <Bar className="mt-3 h-4 w-2/3" />
          <div className="mt-6 space-y-3">
            <div className="flex items-center gap-3">
              <div className="size-9 rounded-lg bg-raised" />
              <div className="space-y-2">
                <Bar className="h-3.5 w-28" />
                <Bar className="h-3 w-20" />
              </div>
            </div>
            <div className="flex items-center gap-3">
              <div className="size-9 rounded-lg bg-raised" />
              <div className="space-y-2">
                <Bar className="h-3.5 w-28" />
                <Bar className="h-3 w-20" />
              </div>
            </div>
          </div>
          <div className="mt-5 rounded-2xl bg-raised p-4">
            <Bar className="h-3 w-20" />
            <Bar className="mt-2 h-6 w-32" />
          </div>
          <div className="mt-8 space-y-3">
            <Bar className="h-6 w-40" />
            <Bar className="h-3.5 w-full" />
            <Bar className="h-3.5 w-11/12" />
            <Bar className="h-3.5 w-9/12" />
          </div>
        </div>
      </div>

      {/* Desktop : visuel a gauche, contenu a droite */}
      <div className="mx-auto hidden max-w-[1200px] px-8 pt-6 pb-12 lg:grid lg:grid-cols-[360px_minmax(0,1fr)] lg:gap-10">
        <div className="space-y-4">
          <div className="aspect-square w-full rounded-2xl bg-raised" />
          <div className="grid grid-cols-4 gap-2">
            {Array.from({ length: 4 }).map((_, i) => (
              <div key={i} className="aspect-square w-full rounded-xl bg-raised" />
            ))}
          </div>
          <div className="rounded-2xl bg-surface p-5 shadow-[var(--shadow-border)]">
            <Bar className="h-3 w-20" />
            <Bar className="mt-2 h-7 w-32" />
          </div>
        </div>
        <div className="min-w-0">
          <Bar className="h-10 w-4/5" />
          <Bar className="mt-3 h-4 w-2/3" />
          <div className="mt-6 space-y-3">
            <div className="flex items-center gap-3">
              <div className="size-9 rounded-lg bg-raised" />
              <div className="space-y-2">
                <Bar className="h-3.5 w-28" />
                <Bar className="h-3 w-20" />
              </div>
            </div>
            <div className="flex items-center gap-3">
              <div className="size-9 rounded-lg bg-raised" />
              <div className="space-y-2">
                <Bar className="h-3.5 w-28" />
                <Bar className="h-3 w-20" />
              </div>
            </div>
          </div>
          <div className="mt-5 rounded-2xl bg-raised p-4">
            <Bar className="h-3 w-20" />
            <Bar className="mt-2 h-6 w-32" />
          </div>
          <div className="mt-8 space-y-3">
            <Bar className="h-6 w-40" />
            <Bar className="h-3.5 w-full" />
            <Bar className="h-3.5 w-11/12" />
            <Bar className="h-3.5 w-9/12" />
          </div>
        </div>
      </div>
    </div>
  );
}

/** Squelette de la page artisan (`/artisan/$id`). */
export function ArtisanProfileSkeleton() {
  return (
    <div aria-hidden className="animate-pulse px-4 pt-8 md:px-8">
      <div className="flex items-center gap-4">
        <div className="size-16 rounded-full bg-raised" />
        <div className="space-y-2">
          <Bar className="h-4 w-40" />
          <Bar className="h-3 w-56" />
        </div>
      </div>
      <div className="mt-6 grid gap-4 sm:grid-cols-2 lg:grid-cols-3">
        {Array.from({ length: 3 }).map((_, i) => (
          <ExperienceCardSkeleton key={i} />
        ))}
      </div>
    </div>
  );
}

/** Squelette de la page evenement (`/event/$id`). */
export function EventDetailSkeleton() {
  return (
    <div aria-hidden className="animate-pulse px-4 pt-6 md:px-8">
      <div className="mx-auto max-w-4xl">
        <div className="aspect-[16/9] w-full rounded-[28px] bg-raised" />
        <Bar className="mt-6 h-8 w-3/5" />
        <Bar className="mt-3 h-4 w-2/5" />
        <div className="mt-6 space-y-2">
          <Bar className="h-3.5 w-full" />
          <Bar className="h-3.5 w-11/12" />
          <Bar className="h-3.5 w-9/12" />
        </div>
      </div>
    </div>
  );
}

/** Grille de cartes experience en cours de chargement. */
export function ExperienceGridSkeleton({ count = 6 }: { count?: number }) {
  return (
    <div aria-hidden className="grid gap-4 sm:grid-cols-2 lg:grid-cols-3">
      {Array.from({ length: count }).map((_, i) => (
        <ExperienceCardSkeleton key={i} />
      ))}
    </div>
  );
}

/**
 * Liste generique en cours de chargement (reservations, messages,
 * notifications, tickets...). `variant` adapte la forme des lignes.
 */
export function ListRowsSkeleton({
  count = 4,
  variant = "card",
}: {
  count?: number;
  variant?: "card" | "row";
}) {
  return (
    <div aria-hidden className="animate-pulse space-y-3">
      {Array.from({ length: count }).map((_, i) =>
        variant === "row" ? (
          <div key={i} className="flex items-center gap-3 rounded-2xl bg-surface p-3 shadow-[var(--shadow-border)]">
            <div className="size-12 shrink-0 rounded-xl bg-raised" />
            <div className="min-w-0 flex-1 space-y-2">
              <Bar className="h-3.5 w-2/5" />
              <Bar className="h-3 w-3/5" />
            </div>
          </div>
        ) : (
          <div key={i} className="rounded-2xl bg-surface p-4 shadow-[var(--shadow-border)]">
            <div className="flex items-center justify-between gap-3">
              <Bar className="h-4 w-1/3" />
              <Bar className="h-3 w-16" />
            </div>
            <Bar className="mt-3 h-3 w-2/3" />
            <Bar className="mt-2 h-3 w-1/3" />
          </div>
        ),
      )}
    </div>
  );
}
