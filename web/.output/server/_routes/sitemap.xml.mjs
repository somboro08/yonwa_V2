import { c as getRequestProtocol, i as defineEventHandler, l as setHeader, s as getRequestHost } from "../_libs/h3+rou3+srvx.mjs";
//#region server/routes/sitemap.xml.get.ts
/**
* Route Nitro : /sitemap.xml dynamique.
* Les URL absolues sont construites depuis l'hôte de la requête, donc le
* sitemap est toujours valide quel que soit le domaine (local, Netlify,
* domaine final). Les expériences et événements actifs sont ajoutés depuis
* Supabase ; en cas d'échec, seules les pages statiques sont listées.
*/
var STATIC_ROUTES = [
	{
		path: "/",
		changefreq: "daily",
		priority: "1.0"
	},
	{
		path: "/explore",
		changefreq: "daily",
		priority: "0.9"
	},
	{
		path: "/series",
		changefreq: "daily",
		priority: "0.8"
	},
	{
		path: "/installer",
		changefreq: "monthly",
		priority: "0.4"
	},
	{
		path: "/artisan-application",
		changefreq: "monthly",
		priority: "0.5"
	}
];
function escapeXml(value) {
	return value.replaceAll("&", "&amp;").replaceAll("<", "&lt;").replaceAll(">", "&gt;").replaceAll("\"", "&quot;");
}
async function fetchIds(baseUrl, headers, table) {
	const controller = new AbortController();
	const timer = setTimeout(() => controller.abort(), 6e3);
	try {
		const res = await fetch(`${baseUrl}/rest/v1/${table}?select=id&is_active=eq.true&limit=500`, {
			headers,
			signal: controller.signal
		});
		if (!res.ok) return [];
		return (await res.json()).map((r) => String(r.id ?? "")).filter(Boolean);
	} catch {
		return [];
	} finally {
		clearTimeout(timer);
	}
}
var sitemap_xml_get_default = defineEventHandler(async (event) => {
	const origin = `${getRequestProtocol(event) === "http" ? "http" : "https"}://${getRequestHost(event).split(",")[0].trim()}`;
	const today = (/* @__PURE__ */ new Date()).toISOString().slice(0, 10);
	const supabaseUrl = (process.env.VITE_SUPABASE_URL ?? "").trim();
	const anonKey = (process.env.VITE_SUPABASE_ANON_KEY ?? "").trim();
	let experienceIds = [];
	let eventIds = [];
	if (supabaseUrl && anonKey) {
		const headers = {
			apikey: anonKey,
			Authorization: `Bearer ${anonKey}`
		};
		const [exp, evt] = await Promise.all([fetchIds(supabaseUrl, headers, "experiences"), fetchIds(supabaseUrl, headers, "events")]);
		experienceIds = exp;
		eventIds = evt;
	}
	const urls = [];
	for (const r of STATIC_ROUTES) urls.push(`  <url>\n    <loc>${escapeXml(`${origin}${r.path}`)}</loc>\n    <lastmod>${today}</lastmod>\n    <changefreq>${r.changefreq}</changefreq>\n    <priority>${r.priority}</priority>\n  </url>`);
	for (const id of experienceIds) urls.push(`  <url>\n    <loc>${escapeXml(`${origin}/experience/${encodeURIComponent(id)}`)}</loc>\n    <changefreq>weekly</changefreq>\n    <priority>0.7</priority>\n  </url>`);
	for (const id of eventIds) urls.push(`  <url>\n    <loc>${escapeXml(`${origin}/event/${encodeURIComponent(id)}`)}</loc>\n    <changefreq>weekly</changefreq>\n    <priority>0.6</priority>\n  </url>`);
	setHeader(event, "content-type", "application/xml; charset=utf-8");
	return `<?xml version="1.0" encoding="UTF-8"?>\n<urlset xmlns="http://www.sitemaps.org/schemas/sitemap/0.9">\n${urls.join("\n")}\n</urlset>`;
});
//#endregion
export { sitemap_xml_get_default as default };
