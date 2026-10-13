import { createFileRoute } from "@tanstack/react-router";
import { EVENTS, EXPERIENCES } from "@/lib/yonwa/data";

const SITE_URL = "https://yonwa.korogone.site";
const SUPABASE_URL = String(import.meta.env.VITE_SUPABASE_URL ?? "").replace(/\/$/, "");
const SUPABASE_ANON_KEY = String(import.meta.env.VITE_SUPABASE_ANON_KEY ?? "");

type ExperienceRow = {
  id: string;
  guide_id?: string | null;
  created_at?: string | null;
};

type EventRow = {
  id: string;
  created_at?: string | null;
};

async function loadPublicRows<T>(table: string, columns: string): Promise<T[]> {
  if (!SUPABASE_URL.startsWith("https://") || !SUPABASE_ANON_KEY) return [];
  try {
    const url = new URL(`/rest/v1/${table}`, SUPABASE_URL);
    url.searchParams.set("select", columns);
    url.searchParams.set("is_active", "eq.true");
    url.searchParams.set("order", "created_at.desc");
    const response = await fetch(url, {
      headers: {
        apikey: SUPABASE_ANON_KEY,
        authorization: `Bearer ${SUPABASE_ANON_KEY}`,
      },
      signal: AbortSignal.timeout(2500),
    });
    if (!response.ok) return [];
    const rows: unknown = await response.json();
    return Array.isArray(rows) ? (rows as T[]) : [];
  } catch {
    return [];
  }
}

function escapeXml(value: string): string {
  return value
    .replaceAll("&", "&amp;")
    .replaceAll("<", "&lt;")
    .replaceAll(">", "&gt;")
    .replaceAll('"', "&quot;")
    .replaceAll("'", "&apos;");
}

function urlEntry(path: string, lastmod?: string | null): string {
  const date = lastmod && !Number.isNaN(Date.parse(lastmod))
    ? `<lastmod>${new Date(lastmod).toISOString()}</lastmod>`
    : "";
  return `<url><loc>${escapeXml(`${SITE_URL}${path}`)}</loc>${date}</url>`;
}

async function createSitemap(): Promise<Response> {
  const [experienceRows, eventRows] = await Promise.all([
    loadPublicRows<ExperienceRow>("experiences", "id,guide_id,created_at"),
    loadPublicRows<EventRow>("events", "id,created_at"),
  ]);

  const experienceUrls = experienceRows.length
    ? experienceRows.map((row) => urlEntry(`/experience/${encodeURIComponent(row.id)}`, row.created_at))
    : EXPERIENCES.map((experience) => urlEntry(`/experience/${encodeURIComponent(experience.id)}`));
  const artisanIds = [...new Set(experienceRows.map((row) => row.guide_id).filter((id): id is string => Boolean(id)))];
  const artisanUrls = artisanIds.length
    ? artisanIds.map((id) => urlEntry(`/artisan/${encodeURIComponent(id)}`))
    : [...new Set(EXPERIENCES.map((experience) => experience.guideId))]
        .map((id) => urlEntry(`/artisan/${encodeURIComponent(id)}`));
  const eventUrls = eventRows.length
    ? eventRows.map((event) => urlEntry(`/event/${encodeURIComponent(event.id)}`, event.created_at))
    : EVENTS.map((event) => urlEntry(`/event/${encodeURIComponent(event.id)}`));

  const entries = [
    urlEntry("/"),
    urlEntry("/explore"),
    urlEntry("/series"),
    ...experienceUrls,
    ...artisanUrls,
    ...eventUrls,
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

export const Route = createFileRoute("/sitemap.xml")({
  server: {
    handlers: {
      GET: () => createSitemap(),
    },
  },
});
