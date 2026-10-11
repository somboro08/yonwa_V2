/**
 * Middleware Nitro (production) : injecte les tags Open Graph de Yonwa dans
 * les documents HTML. Remplace l'ancien middleware de la plateforme :
 * aucune dépendance externe, aucune télémétrie, aucun script tiers.
 *
 * Source de vérité : `src/lib/og/site.json` + `public/og.jpg`
 * (copiés dans le bundle via l'import ci-dessous — la fonction Vercel ne peut
 * pas lire public/ à l'exécution).
 */
import siteJson from "../../src/lib/og/site.json";

interface YonwaOgEvent {
  url: URL;
  req: { method: string; headers: Headers };
}

const SITE = (siteJson ?? {}) as {
  title?: string;
  description?: string;
};

function escapeHtml(value: string): string {
  return value
    .replaceAll("&", "&amp;")
    .replaceAll("<", "&lt;")
    .replaceAll(">", "&gt;")
    .replaceAll('"', "&quot;");
}

function requestHost(event: YonwaOgEvent): string {
  const raw =
    event.req.headers.get("x-forwarded-host") ??
    event.req.headers.get("host") ??
    event.url.host;
  return raw.split(",")[0].trim().split(":")[0].toLowerCase();
}

function ogTags(host: string): string {
  const title = escapeHtml(String(SITE.title ?? "Yonwa").trim() || "Yonwa");
  const description = String(SITE.description ?? "").trim();
  const tags = [
    `<meta name="twitter:card" content="summary_large_image">`,
    `<meta property="og:title" content="${title}">`,
    `<meta property="og:type" content="website">`,
    `<meta property="og:site_name" content="Yonwa">`,
  ];
  if (description) {
    tags.push(`<meta property="og:description" content="${escapeHtml(description)}">`);
  }
  if (host && host.includes(".") && !/^\d{1,3}(\.\d{1,3}){3}$/.test(host)) {
    tags.push(`<meta property="og:image" content="https://${host}/og.jpg">`);
    tags.push(`<meta property="og:image:width" content="1200">`);
    tags.push(`<meta property="og:image:height" content="630">`);
  }
  return tags.join("");
}

function isDocumentPath(path: string): boolean {
  return (
    !path.startsWith("/api/") &&
    !path.startsWith("/@") &&
    !path.startsWith("/node_modules") &&
    !/\.[a-z0-9]+$/i.test(path)
  );
}

export default async function yonwaOgMiddleware(
  event: YonwaOgEvent,
  next: () => unknown | Promise<unknown>,
): Promise<unknown> {
  if ((event.req.method ?? "GET").toUpperCase() !== "GET") return next();
  // Compatibilité avec l'ancien format de lien d'installation (?install=1).
  if (event.url.searchParams.get("install") === "1" && isDocumentPath(event.url.pathname)) {
    return Response.redirect(new URL("/installer", event.url), 302);
  }
  if (!isDocumentPath(event.url.pathname)) return next();

  const result = await next();
  if (
    !(result instanceof Response) ||
    !result.body ||
    !String(result.headers.get("content-type") ?? "").includes("text/html") ||
    result.headers.get("content-encoding")
  ) {
    return result;
  }

  const host = requestHost(event);
  const tags = ogTags(host);
  const transformed = result.body.pipeThrough(
    new TransformStream<Uint8Array, Uint8Array>({
      transform(chunk, controller) {
        const text = Buffer.from(chunk).toString("utf8");
        controller.enqueue(
          Buffer.from(text.replace(/<\/head>/i, `${tags}</head>`), "utf8"),
        );
      },
    }),
  );
  const headers = new Headers(result.headers);
  headers.delete("content-length");
  return new Response(transformed, {
    status: result.status,
    statusText: result.statusText,
    headers,
  });
}
