import { createRootRoute, HeadContent, Outlet } from "@tanstack/react-router";
import { AppFrame } from "@/components/app-frame";
import appCss from "../styles.css?url";

const APP_NAME = "Yonwa";

export const Route = createRootRoute({
  head: () => ({
    meta: [
      { charSet: "utf-8" },
      { name: "viewport", content: "width=device-width, initial-scale=1" },
      { title: "Yonwa — Expériences culturelles au Bénin" },
      { name: "robots", content: "index, follow, max-image-preview:large" },
      { property: "og:locale", content: "fr_BJ" },
      { property: "og:type", content: "website" },
      { property: "og:site_name", content: APP_NAME },
      { property: "og:title", content: "Yonwa — Expériences culturelles au Bénin" },
      {
        property: "og:description",
        content: "Découvrez les savoir-faire du Bénin et réservez une expérience auprès d'artisans et de guides locaux.",
      },
      { property: "og:image", content: "https://yonwa.korogone.site/og.jpg" },
      { name: "twitter:card", content: "summary_large_image" },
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
  // Yonwa Web is a Vite SPA. Rendering a second <html>/<body> tree inside
  // #app made browser focus/selection behaviour undefined and could crash
  // some browser builds when an input received focus.
  component: () => (
    <>
      <HeadContent />
      <AppFrame>
        <Outlet />
      </AppFrame>
    </>
  ),
});
