#!/usr/bin/env node
/** Timeline fine du pont de session Google (sans passer par Google : jetons réels injectés). */
import { chromium } from "playwright";
import { readFileSync } from "node:fs";

const BASE = (process.argv[2] || "http://192.168.236.63:8085").replace(/\/+$/, "");
const SUPABASE_URL =
  process.env.VITE_SUPABASE_URL ||
  (readFileSync(new URL("../.env", import.meta.url), "utf8").match(/^VITE_SUPABASE_URL=(.+)$/m)?.[1] ?? "").trim();
const QA_EMAIL = process.env.QA_EMAIL || "qa.artisan.1153591368@gmail.com";
const QA_PASSWORD = process.env.QA_PASSWORD || "";
const ANON = (readFileSync(new URL("../.env", import.meta.url), "utf8").match(/^VITE_SUPABASE_ANON_KEY=(.+)$/m)?.[1] ?? "").trim();
const CHROME = process.env.QA_CHROMIUM || "";
const PREFIX = process.env.QA_PREFIX || "debug-";

const out = { base: BASE, timeline: [], console: [], bad: [], final: {} };

const browser = await chromium.launch({
  headless: true,
  args: ["--no-sandbox", "--disable-dev-shm-usage"],
  ...(CHROME ? { executablePath: CHROME } : {}),
});
const page = await browser.newPage({ viewport: { width: 1440, height: 900 } });
page.on("console", (m) => {
  if (m.type() === "error" || m.type() === "warning") out.console.push(`[${m.type()}] ${m.text()}`);
});
page.on("pageerror", (e) => out.console.push(`[pageerror] ${e.message}`));
page.on("response", (r) => {
  if (r.status() >= 400) out.bad.push(`${r.status()} ${r.request().method()} ${r.url()}`);
});
page.on("requestfailed", (r) => out.bad.push(`FAILED ${r.url()} :: ${r.failure()?.errorText}`));

// tokens réels
const tokenRes = await fetch(`${SUPABASE_URL}/auth/v1/token?grant_type=password`, {
  method: "POST",
  headers: { apikey: ANON, "Content-Type": "application/json" },
  body: JSON.stringify({ email: QA_EMAIL, password: QA_PASSWORD }),
});
const tokens = await tokenRes.json();
out.tokens = tokenRes.status;

await page.goto(BASE + "/", { waitUntil: "domcontentloaded", timeout: 60000 });
await page.waitForTimeout(2500);
const skip = page.getByText("Passer", { exact: true }).first();
try {
  await skip.waitFor({ state: "visible", timeout: 8000 });
  await skip.click({ timeout: 5000 });
} catch { /* déjà vu */ }

// capteur de messages (n'interfère pas avec le handler réel)
await page.evaluate(() => {
  window.__msgs = [];
  window.addEventListener("message", (e) => {
    window.__msgs.push({ origin: e.origin, data: typeof e.data === "object" ? e.data : String(e.data).slice(0, 120) });
  });
});

// ouvrir la sheet d'auth pour installer le handler handleGoogle réel
const headerLogin = page.locator("header").getByRole("button", { name: "Se connecter" });
if (await headerLogin.isVisible().catch(() => false)) await headerLogin.click({ timeout: 8000 });
await page.locator("#em").waitFor({ state: "visible", timeout: 8000 });

// on déclenche handleGoogle pour lui-même (popup about:blank + listener),
// puis on navigue une fenêtre secondaire vers le callback avec les vrais jetons.
const popupPromise = page.waitForEvent("popup", { timeout: 15000 });
await page.getByRole("button", { name: "Continuer avec Google" }).click({ timeout: 800 }).catch(() => {});
let popup = null;
try { popup = await popupPromise; } catch { out.noPopup = true; }

const u = new URL(BASE);
const cb = new URL(`http://localhost:${u.port || "808"}/auth/callback`);
cb.searchParams.set("yonwa_origin", u.origin);
cb.hash = new URLSearchParams({
  access_token: tokens.access_token,
  refresh_token: tokens.refresh_token,
  expires_in: String(tokens.expires_in ?? 3600),
  token_type: tokens.token_type ?? "bearer",
}).toString();
out.callback = cb.origin + cb.pathname + "?yonwa_origin=…#<tokens>";

// Laisser handleGoogle positionner son popup, puis ouvrir une fenêtre FRAÎCHE
// (opener intact, sans détour Google) : on reproduit le livrable de jetons.
if (popup) {
  await popup
    .waitForURL((uu) => /auth\/v1\/authorize|accounts\.google/.test(uu.href), { timeout: 15000 })
    .catch(() => {});
  out.popupBeforeGoto = popup.url().slice(0, 160);
}
out.freshPopup = await page.evaluate((url) => Boolean(window.open(url, "yonwa-google-qa")), cb.toString());

// timeline : 45 s max, un point toutes les 800 ms
const t0 = Date.now();
for (let i = 0; i < 56; i++) {
  await page.waitForTimeout(800);
  const snap = await page.evaluate(() => ({
    t: Date.now(),
    msgs: window.__msgs?.length ?? -1,
    lastMsg: (window.__msgs || []).at(-1) || null,
    keys: Object.keys(localStorage).filter((k) => k.includes("auth-token")),
    sheet: Boolean(document.querySelector("#em")),
    loginBtn: Boolean([...document.querySelectorAll("header button")].find((b) => b.textContent?.includes("Se connecter"))),
    toasts: [...document.querySelectorAll("[data-sonner-toast]")].map((t) => t.textContent),
    headerUser: Boolean([...document.querySelectorAll("header button")].find((b) => /profil|déconnexion|menu/i.test(b.getAttribute("aria-label") || b.textContent || ""))),
  }));
  out.timeline.push({ ms: Date.now() - t0, ...snap });
  if (snap.toasts.length && !snap.sheet) break;
}
if (popup) await popup.close().catch(() => {});
out.final = out.timeline.at(-1);
await page.screenshot({ path: `screenshots/${PREFIX}qa-google-bridge-debug.png` });
await browser.close();
console.log(JSON.stringify(out, null, 2));
