import { createRootRoute, HeadContent, Link, Outlet, Scripts } from "@tanstack/react-router";
import { AppFrame } from "@/components/app-frame";
import appCss from "../styles.css?url";

const APP_NAME = "Yonwa";

export const Route = createRootRoute({
  head: () => ({
    meta: [
      { charSet: "utf-8" },
      { name: "viewport", content: "width=device-width, initial-scale=1" },
      { title: "Yonwa — Expériences culturelles au Bénin" },
      { name: "og:locale", content: "fr_BJ" },
      { name: "og:type", content: "website" },
      { name: "og:site_name", content: APP_NAME },
      { name: "og:title", content: "Yonwa — Expériences culturelles au Bénin" },
      {
        name: "og:description",
        content: "Découvrez et réservez des expériences culturelles auprès d’artisans et de guides locaux au Bénin.",
      },
      { name: "og:image", content: "https://yonwa.korogone.site/og.jpg" },
      { name: "twitter:card", content: "summary_large_image" },
      { name: "robots", content: "index, follow, max-image-preview:large" },
      { name: "theme-color", content: "#0B1220" },
      { name: "mobile-web-app-capable", content: "yes" },
      { name: "apple-mobile-web-app-capable", content: "yes" },
      { name: "apple-mobile-web-app-title", content: APP_NAME },
      {
        name: "apple-mobile-web-app-status-bar-style",
        content: "black-translucent",
      },
      {
        name: "description",
        content:
          "Yonwa — le marketplace des expériences culturelles béninoises. Réserver une immersion auprès d’artisans, danseurs et guides locaux.",
      },
      {
        name: "keywords",
        content:
          "Bénin, expériences culturelles, artisans béninois, tourisme Bénin, Cotonou, Ouidah, Porto-Novo, Ganvié, Abomey, danse Gèlèdé, poterie, gastronomie béninoise, visite guidée",
      },
      { name: "author", content: "Yonwa" },
      { name: "robots", content: "index, follow" },
    ],
    links: [
      { rel: "icon", type: "image/svg+xml", href: "/favicon.svg" },
      { rel: "stylesheet", href: appCss },
      { rel: "manifest", href: "/manifest.webmanifest" },
      { rel: "apple-touch-icon", sizes: "180x180", href: "/icons/apple-touch-icon.png" },
      {
        rel: "stylesheet",
        href: "https://fonts.googleapis.com/css2?family=Roboto:ital,wght@0,400;0,500;0,700;1,400&display=swap",
      },
    ],
  }),
  component: RootDocument,
  notFoundComponent: NotFoundPage,
});

function NotFoundPage() {
  return (
    <main className="mx-auto flex min-h-[60vh] max-w-xl flex-col items-center justify-center gap-3 px-6 text-center">
      <p className="text-sm font-semibold uppercase tracking-widest text-zinc-500">Erreur 404</p>
      <h1 className="text-2xl font-semibold">Cette page est introuvable</h1>
      <p className="text-zinc-600">Le lien est peut-être incorrect ou cette page n’existe plus.</p>
      <Link to="/" className="mt-2 underline underline-offset-4">Retour à l’accueil</Link>
    </main>
  );
}

function RootDocument() {
  return (
    <html lang="fr-BJ">
      <head>
        <HeadContent />
      </head>
      <body>
        <AppFrame>
          <Outlet />
        </AppFrame>
        <Scripts />
      </body>
    </html>
  );
}
