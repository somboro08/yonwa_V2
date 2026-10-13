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
import { EVENTS, EXPERIENCES } from "../../src/lib/yonwa/data";

interface YonwaOgEvent {
  url: URL;
  req: { method: string };
}

const SITE = (siteJson ?? {}) as {
  title?: string;
  description?: string;
};

const SITE_URL = "https://yonwa.korogone.site";
const PUBLIC_EXPERIENCES_URL =
  `${String(import.meta.env.VITE_SUPABASE_URL ?? "").replace(/\/$/, "")}/rest/v1/experiences`;
const PUBLIC_EVENTS_URL =
  `${String(import.meta.env.VITE_SUPABASE_URL ?? "").replace(/\/$/, "")}/rest/v1/events`;
const PUBLIC_ANON_KEY = String(import.meta.env.VITE_SUPABASE_ANON_KEY ?? "");

type PublicExperience = {
  id: string;
  title: string;
  tagline?: string | null;
  description?: string | null;
  city?: string | null;
  guide_id?: string | null;
  guide_name?: string | null;
  guide_bio?: string | null;
  images?: string[] | null;
  created_at?: string | null;
};

type PublicEvent = {
  id: string;
  title: string;
  subtitle?: string | null;
  description?: string | null;
  poster_url?: string | null;
  event_date?: string | null;
  created_at?: string | null;
};

type PublicCatalog = {
  experiences: PublicExperience[];
  events: PublicEvent[];
};

let cachedCatalog: { expiresAt: number; value: Promise<PublicCatalog> } | undefined;

function fallbackCatalog(): PublicCatalog {
  return {
    experiences: EXPERIENCES.map((experience) => ({
      id: experience.id,
      title: experience.title,
      tagline: experience.tagline,
      description: experience.description,
      city: experience.city,
      guide_id: experience.guideId,
      guide_name: experience.guideName,
      guide_bio: experience.guideBio,
      images: experience.images,
    })),
    events: EVENTS.map((event) => ({
      id: event.id,
      title: event.title,
      subtitle: event.subtitle,
      description: event.description,
      poster_url: event.posterUrl,
      event_date: event.eventDate,
    })),
  };
}

async function fetchPublicRows<T>(url: string): Promise<T[]> {
  if (!PUBLIC_ANON_KEY || !url.startsWith("https://")) return [];
  const response = await fetch(url, {
    headers: {
      apikey: PUBLIC_ANON_KEY,
      authorization: `Bearer ${PUBLIC_ANON_KEY}`,
    },
    signal: AbortSignal.timeout(2500),
  });
  if (!response.ok) return [];
  const rows: unknown = await response.json();
  return Array.isArray(rows) ? (rows as T[]) : [];
}

async function getPublicCatalog(): Promise<PublicCatalog> {
  if (cachedCatalog && cachedCatalog.expiresAt > Date.now()) {
    return cachedCatalog.value;
  }
  const value = Promise.all([
    fetchPublicRows<PublicExperience>(
      `${PUBLIC_EXPERIENCES_URL}?select=id,title,tagline,description,city,guide_id,guide_name,images,created_at&is_active=eq.true&order=created_at.desc`,
    ),
    fetchPublicRows<PublicEvent>(
      `${PUBLIC_EVENTS_URL}?select=id,title,subtitle,description,poster_url,event_date,created_at&is_active=eq.true&order=event_date.asc`,
    ),
  ])
    .then(([experiences, events]) => {
      const fallback = fallbackCatalog();
      return {
        experiences: experiences.length ? experiences : fallback.experiences,
        events: events.length ? events : fallback.events,
      };
    })
    .catch(() => fallbackCatalog());
  cachedCatalog = { expiresAt: Date.now() + 5 * 60_000, value };
  return value;
}

function xmlEscape(value: string): string {
  return value
    .replaceAll("&", "&amp;")
    .replaceAll("<", "&lt;")
    .replaceAll(">", "&gt;")
    .replaceAll('"', "&quot;")
    .replaceAll("'", "&apos;");
}

function sitemapEntry(path: string, lastmod?: string | null): string {
  const date = lastmod && !Number.isNaN(Date.parse(lastmod))
    ? `<lastmod>${new Date(lastmod).toISOString()}</lastmod>`
    : "";
  return `<url><loc>${xmlEscape(`${SITE_URL}${path}`)}</loc>${date}</url>`;
}

async function sitemapResponse(): Promise<Response> {
  const catalog = await getPublicCatalog();
  const entries = [
    sitemapEntry("/"),
    sitemapEntry("/explore"),
    sitemapEntry("/series"),
    ...catalog.experiences.map((experience) =>
      sitemapEntry(`/experience/${encodeURIComponent(experience.id)}`, experience.created_at),
    ),
    ...[...new Map(
      catalog.experiences
        .filter((experience) => experience.guide_id)
        .map((experience) => [experience.guide_id!, experience]),
    ).values()].map((experience) =>
      sitemapEntry(`/artisan/${encodeURIComponent(experience.guide_id!)}`, experience.created_at),
    ),
    ...catalog.events.map((event) =>
      sitemapEntry(`/event/${encodeURIComponent(event.id)}`, event.created_at),
    ),
  ];
  return new Response(
    `<?xml version="1.0" encoding="UTF-8"?><urlset xmlns="http://www.sitemaps.org/schemas/sitemap/0.9">${entries.join("")}</urlset>`,
    {
      headers: {
        "content-type": "application/xml; charset=utf-8",
        "cache-control": "public, max-age=0, s-maxage=300, stale-while-revalidate=3600",
      },
    },
  );
}

async function routeMetadata(path: string) {
  const match = path.match(/^\/(experience|artisan|event)\/([^/]+)\/?$/);
  const catalog = await getPublicCatalog();
  const fallback = {
    title: String(SITE.title ?? "Yonwa — Expériences culturelles au Bénin"),
    description: String(SITE.description ?? "Découvrez les expériences culturelles du Bénin avec Yonwa."),
    image: `${SITE_URL}/og.jpg`,
  };
  if (!match) return fallback;
  const [, kind, rawId] = match;
  let id = rawId;
  try {
    id = decodeURIComponent(rawId);
  } catch {
    return fallback;
  }
  if (kind === "experience") {
    const experience = catalog.experiences.find((item) => item.id === id);
    if (experience) {
      return {
        title: `${experience.title} à ${experience.city ?? "Bénin"} | Yonwa`,
        description: String(experience.tagline || experience.description || fallback.description).slice(0, 200),
        image: experience.images?.[0] || fallback.image,
      };
    }
  }
  if (kind === "event") {
    const event = catalog.events.find((item) => item.id === id);
    if (event) {
      return {
        title: `${event.title} | Yonwa`,
        description: String(event.description || event.subtitle || fallback.description).slice(0, 200),
        image: event.poster_url || fallback.image,
      };
    }
  }
  if (kind === "artisan") {
    const experience = catalog.experiences.find((item) => item.guide_id === id);
    if (experience) {
      return {
        title: `${experience.guide_name || "Artisan"}, artisan à ${experience.city ?? "Bénin"} | Yonwa`,
        description: String(experience.guide_bio || experience.tagline || fallback.description).slice(0, 200),
        image: experience.images?.[0] || fallback.image,
      };
    }
  }
  return fallback;
}

function escapeHtml(value: string): string {
  return value
    .replaceAll("&", "&amp;")
    .replaceAll("<", "&lt;")
    .replaceAll(">", "&gt;")
    .replaceAll('"', "&quot;");
}

function ogTags(path: string, metadata: Awaited<ReturnType<typeof routeMetadata>>): string[] {
  const title = escapeHtml(metadata.title.trim() || "Yonwa");
  const description = escapeHtml(metadata.description.trim());
  const image = escapeHtml(metadata.image);
  const canonical = `${SITE_URL}${path}`;
  return [
    `<meta name="twitter:card" content="summary_large_image">`,
    `<meta property="og:title" content="${title}">`,
    `<meta property="og:type" content="website">`,
    `<meta property="og:site_name" content="Yonwa">`,
    `<meta property="og:description" content="${description}">`,
    `<meta property="og:image" content="${image}">`,
    `<meta property="og:url" content="${canonical}">`,
    `<link rel="canonical" href="${canonical}">`,
  ];
}

function missingTags(html: string, tags: string[]): string {
  const missing = tags.filter((tag) => {
    const meta = tag.match(/^<meta\s+(name|property)="([^"]+)"/i);
    if (meta) {
      const [, attribute, value] = meta;
      const escaped = value.replace(/[.*+?^${}()|[\]\\]/g, "\\$&");
      return !new RegExp(`<meta\\b[^>]*\\b${attribute}=["']${escaped}["']`, "i").test(html);
    }
    if (tag.startsWith('<link rel="canonical"')) {
      return !/<link\b[^>]*\brel=["']canonical["']/i.test(html);
    }
    return true;
  });
  return missing.join("");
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
  if (event.url.pathname === "/sitemap.xml") return sitemapResponse();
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

  const metadata = await routeMetadata(event.url.pathname);
  const tags = ogTags(event.url.pathname, metadata);
  const transformed = result.body.pipeThrough(
    new TransformStream<Uint8Array, Uint8Array>({
      transform(chunk, controller) {
        const text = Buffer.from(chunk).toString("utf8");
        controller.enqueue(Buffer.from(
          text.replace(/<\/head>/i, `${missingTags(text, tags)}</head>`),
          "utf8",
        ));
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
