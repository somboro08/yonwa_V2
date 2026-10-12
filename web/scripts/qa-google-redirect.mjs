#!/usr/bin/env node
/**
 * QA du correctif de redirection Google :
 *  1. l'origine ouverte par l'utilisateur (ex. http://192.168.236.63:8085) doit
 *     envoyer à Supabase un redirect_to ALLOW-LISTÉ (pont localhost: même port),
 *     et non pas être rejetée → redirection vers le site_url Apache :8080 ;
 *  2. le pont de session : la page /auth/callback servie par localhost renvoie
 *     les jetons à la fenêtre mère (IP locale) qui adopte la session.
 *
 * Usage : node scripts/qa-google-redirect.mjs [BASE]   (defaut http://192.168.236.63:8085)
 */
import { chromium } from "playwright";
import { readFileSync } from "node:fs";

const BASE = (process.argv[2] || "http://192.168.236.63:8085").replace(/\/+$/, "");
const SUPABASE_URL =
  process.env.VITE_SUPABASE_URL ||
  (readFileSync(new URL("../.env", import.meta.url), "utf8").match(/^VITE_SUPABASE_URL=(.+)$/m)?.[1] ?? "").trim();
const QA_EMAIL = process.env.QA_EMAIL || "qa.artisan.1153591368@gmail.com";
const QA_PASSWORD = process.env.QA_PASSWORD || "";
const ANON = (readFileSync(new URL("../.env", import.meta.url), "utf8").match(/^VITE_SUPABASE_ANON_KEY=(.+)$/m)?.[1] ?? "").trim();
const existing = process.env.QA_CHROMIUM || "";
const PREFIX = process.env.QA_PREFIX || "";

const report = { base: BASE, redirect: null, allowList: null, bridge: {}, console: [], bad: [] };

const browser = await chromium.launch({
  headless: true,
  args: ["--no-sandbox", "--disable-dev-shm-usage"],
  ...(existing ? { executablePath: existing } : {}),
});
const page = await browser.newPage({ viewport: { width: 1440, height: 900 } });
page.on("console", (m) => {
  if (m.type() === "error" || m.type() === "warning") report.console.push(`[${m.type()}] ${m.text()}`);
});
page.on("pageerror", (e) => report.console.push(`[pageerror] ${e.message}`));
page.on("response", (r) => {
  if (r.status() >= 400) report.bad.push(`${r.status()} ${r.request().method()} ${r.url()}`);
});

// ── tokens réels (compte QA) pour rejouer le retour du OAuth ────────────────
try {
  const tokenRes = await fetch(`${SUPABASE_URL}/auth/v1/token?grant_type=password`, {
    method: "POST",
    headers: { apikey: ANON, "Content-Type": "application/json" },
    body: JSON.stringify({ email: QA_EMAIL, password: QA_PASSWORD }),
  });
  report.tokens = tokenRes.status;
  report.tokenBody = await tokenRes.json();
} catch (e) {
  report.tokens = `error ${String(e).slice(0, 120)}`;
}

// ── 1. ouvrir l'app sur l'origine testée ────────────────────────────────────
await page.goto(BASE + "/", { waitUntil: "domcontentloaded", timeout: 60000 });
await page.waitForTimeout(3000);
const skip = page.getByText("Passer", { exact: true }).first();
try {
  await skip.waitFor({ state: "visible", timeout: 10000 });
  await skip.click({ timeout: 5000 });
  await page.locator("div.fixed.inset-0.z-40").first().waitFor({ state: "detached", timeout: 8000 });
} catch { /* déjà vu */ }

// ── 2. cliquer « Continuer avec Google » et capter l'URL d'autorisation ─────
const headerLogin = page.locator("header").getByRole("button", { name: "Se connecter" });
if (await headerLogin.isVisible().catch(() => false)) {
  await headerLogin.click({ timeout: 8000 });
}
await page.locator("#em").waitFor({ state: "visible", timeout: 8000 });
const signupHeading = page.getByRole("heading", { name: "Créer un compte" });
if (await signupHeading.isVisible().catch(() => false)) {
  await page.getByRole("button", { name: "Déjà un compte ? Se connecter" }).click();
  await page.locator("#em").waitFor({ state: "visible" });
}

/** Extrait redirect_to d'une URL Supabase (paramètre direct) ou de Google (opparams encodés en boucle). */
function extractRedirectTo(url) {
  try {
    const u = new URL(url);
    const direct = u.searchParams.get("redirect_to");
    if (direct && direct.startsWith("http")) return direct;
    let s = u.searchParams.get("opparams") || "";
    for (let i = 0; i < 6 && s; i++) {
      const m = s.match(/[?&]redirect_to=([^&#]+)/);
      if (m) {
        try {
          const v = decodeURIComponent(m[1]);
          if (v.startsWith("http")) return v;
        } catch { /* continue */ }
      }
      let d;
      try { d = decodeURIComponent(s); } catch { break; }
      if (d === s) break;
      s = d;
    }
  } catch { /* about:blank */ }
  return null;
}

const popupPromise = page.waitForEvent("popup", { timeout: 20000 });
await page.getByRole("button", { name: "Continuer avec Google" }).click({ timeout: 800 });
const popup = await popupPromise;
popup.on("console", (m) => {
  if (m.type() === "error" || m.type() === "warning") report.console.push(`[popup ${m.type()}] ${m.text()}`);
});
popup.on("pageerror", (e) => report.console.push(`[popup pageerror] ${e.message}`));
popup.on("framenavigated", (f) => {
  if (f === popup.mainFrame()) {
    report.popupNav = report.popupNav || [];
    report.popupNav.push(f.url().slice(0, 140));
  }
});
let authorizeRequest = null;
popup.on("request", (req) => {
  if (!authorizeRequest && req.url().includes("/auth/v1/authorize")) authorizeRequest = req.url();
});
await popup
  .waitForURL((u) => u.href.includes("/auth/v1/authorize") || u.href.includes("accounts.google.com"), { timeout: 20000 })
  .catch(() => {});
await popup.waitForTimeout(800);
const authorizeUrl = authorizeRequest || popup.url();
const redirectTo = extractRedirectTo(authorizeUrl) || extractRedirectTo(popup.url());
report.redirect = {
  origin: await page.evaluate(() => window.location.origin),
  authorize: authorizeUrl.slice(0, 400),
  redirectTo,
};

// ── 3. la liste blanche Supabase accepte-t-elle ce redirect_to ? ────────────
if (redirectTo) {
  try {
    const v = await fetch(
      `${SUPABASE_URL}/auth/v1/verify?token=x&type=email&redirect_to=${encodeURIComponent(redirectTo)}`,
      { redirect: "manual" },
    );
    const loc = v.headers.get("location");
    const expectedPrefix = new URL(redirectTo).origin + "/auth/callback";
    report.allowList = {
      status: v.status,
      location: loc,
      accepted: Boolean(loc && loc.startsWith(expectedPrefix)),
      apacheFallback: Boolean(loc && loc.startsWith("http://localhost:8080")),
    };
  } catch (e) {
    report.allowList = { error: String(e).slice(0, 160) };
  }
}

// ── 4. rejouer le retour OAuth réel : callback sur localhost → fenêtre mère ─
if (redirectTo && report.tokenBody?.access_token) {
  const cb = new URL(redirectTo);
  cb.hash = new URLSearchParams({
    access_token: report.tokenBody.access_token,
    refresh_token: report.tokenBody.refresh_token,
    expires_in: String(report.tokenBody.expires_in ?? 3600),
    token_type: report.tokenBody.token_type ?? "bearer",
  }).toString();
  report.bridge.callbackUrl = cb.origin + cb.pathname + cb.search + "#<tokens>";

  // Même popup (la fenêtre mère reste l'opener) — fidèle au vrai flux.
  await popup.goto(cb.toString(), { waitUntil: "domcontentloaded", timeout: 30000 }).catch((e) => {
    report.bridge.gotoError = String(e).slice(0, 200);
  });
  await page.locator("[data-sonner-toast]").first().waitFor({ state: "visible", timeout: 15000 }).catch(() => {});
  await page.waitForTimeout(1500);
  report.bridge.toasts = await page.locator("[data-sonner-toast]").allInnerTexts().catch(() => []);
  report.bridge.popupFinalUrl = (() => { try { return popup.url().slice(0, 200); } catch { return "<popup fermé>"; } })();
  report.bridge.popupClosed = await popup.evaluate(() => true).then(() => false).catch(() => true);
  report.bridge.sessionKeys = await page.evaluate(() =>
    Object.keys(localStorage).filter((k) => k.includes("auth-token")),
  );
  report.bridge.sheetStillOpen = await page.locator("#em").isVisible().catch(() => false);
  report.bridge.welcome = report.bridge.toasts.some((t) => t.includes("Bienvenue"));
  await page.screenshot({ path: `screenshots/${PREFIX}qa-google-bridge.png` });

  // Repli : si le COOP a coupé l'opener, on rouvre le callback depuis la page.
  if (!report.bridge.welcome) {
    report.bridge.fallback = await page
      .evaluate((url) => {
        const w = window.open(url, "yonwa-google-qa");
        return Boolean(w);
      }, cb.toString())
      .catch((e) => `error ${String(e).slice(0, 120)}`);
    await page.locator("[data-sonner-toast]").first().waitFor({ state: "visible", timeout: 12000 }).catch(() => {});
    await page.waitForTimeout(1200);
    report.bridge.toastsAfterFallback = await page.locator("[data-sonner-toast]").allInnerTexts().catch(() => []);
    report.bridge.sessionKeysAfterFallback = await page.evaluate(() =>
      Object.keys(localStorage).filter((k) => k.includes("auth-token")),
    );
    report.bridge.welcome = report.bridge.toastsAfterFallback.some((t) => t.includes("Bienvenue"));
    await page.screenshot({ path: `screenshots/${PREFIX}qa-google-bridge-fallback.png` });
  }
  await popup.close().catch(() => {});
} else {
  await popup.close().catch(() => {});
}

report.ok =
  Boolean(report.allowList?.accepted) &&
  report.allowList?.apacheFallback === false &&
  report.bridge.welcome === true &&
  report.bridge.sheetStillOpen === false &&
  report.bridge.popupClosed === true &&
  (report.bridge.sessionKeys?.length > 0 || report.bridge.sessionKeysAfterFallback?.length > 0);

await browser.close();
console.log(JSON.stringify(report, null, 2));
