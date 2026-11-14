import { useRouterState } from "@tanstack/react-router";
import { LoaderCircle } from "lucide-react";

/** Overlay global pendant les transitions de route et le chargement SSR. */
export function NavigationProgress() {
  const pending = useRouterState({
    select: (state) => state.status === "pending" || state.isLoading,
  });

  if (!pending) return null;

  return (
    <div
      className="fixed inset-0 z-[70] grid place-items-center bg-bg/45 px-6 backdrop-blur-[2px]"
      role="status"
      aria-live="polite"
      aria-label="Chargement de la page"
    >
      <div className="flex min-w-40 flex-col items-center rounded-3xl bg-surface/90 px-8 py-7 text-center shadow-[var(--shadow-border)]">
        <span className="relative grid size-14 place-items-center">
          <span className="absolute inset-0 rounded-full border-2 border-primary/20" />
          <span className="absolute inset-0 animate-spin rounded-full border-2 border-transparent border-t-primary" />
          <LoaderCircle className="size-6 animate-spin text-primary" aria-hidden="true" />
        </span>
        <span className="mt-3 text-sm font-medium text-fg">Chargement…</span>
      </div>
    </div>
  );
}
