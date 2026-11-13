import { useRouterState } from "@tanstack/react-router";
import { cn } from "@/lib/utils";

/**
 * Barre de progression globale affichée pendant qu'une navigation attend
 * encore ses données (loader de la route cible).
 *
 * Elle est volontairement fine et non bloquante : elle donne le sentiment
 * que l'app travaille sans masquer la page courante, qui reste visible
 * jusqu'à ce que la nouvelle page soit prête.
 */
export function NavigationProgress() {
  const pending = useRouterState({
    select: (s) => s.status === "pending" || s.isLoading,
  });

  return (
    <div
      aria-hidden
      className={cn(
        "pointer-events-none fixed inset-x-0 top-0 z-[70] h-[3px] transition-opacity duration-200",
        pending ? "opacity-100" : "opacity-0",
      )}
    >
      <div className="h-full w-full origin-left bg-primary animate-progress" />
    </div>
  );
}
