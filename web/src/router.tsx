import { createRouter } from "@tanstack/react-router";
import { AppErrorComponent } from "@/lib/error-component";
import { routeTree } from "./routeTree.gen";

export function getRouter() {
  return createRouter({
    routeTree,
    defaultErrorComponent: AppErrorComponent,
    // Feedback de navigation : TanStack Router attend 1 s par defaut avant
    // d'afficher un etat "en attente", ce qui donne l'impression que le clic
    // n'a rien fait. On montre le squelette tot (120 ms) et on le garde au
    // moins 250 ms pour eviter le clignotement sur les navigations rapides.
    defaultPendingMs: 120,
    defaultPendingMinMs: 250,
    // Le prefetch (survol du lien) garde la donnee en cache 60 s : le clic
    // qui suit est alors instantane, sans aller-retour reseau.
    defaultPreloadStaleTime: 60_000,
    defaultPreloadGcTime: 10 * 60_000,
  });
}

declare module "@tanstack/react-router" {
  interface Register {
    router: ReturnType<typeof getRouter>;
  }
}
