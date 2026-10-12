#!/usr/bin/env node
/**
 * QA for two reported bugs:
 *  1. immersive videos playing without sound,
 *  2. review load/publish answering 400 (missing reviews → profiles FK).
 * Signs in with the QA account, posts a real review, then deletes it again
 * with the service-role key so no test data is left behind.
 */
import { chromium } from "playwright";
import { readFileSync, existsSync } from "node:fs";

const BASE = process.argv[2] || "http://127.0.0.1:3000";
const QA_EMAIL = process.env.QA_EMAIL || "qa.artisan.1153591368@gmail.com";
const QA_PASSWORD = process.env.QA_PASSWORD || "";
const SUPABASE_URL =
  process.env.VITE_SUPABASE_URL ||
  (readFileSync(new URL("../.env", import.meta.url), "utf8").match(/^VITE_SUPABASE_URL=(.+)$/m)?.[1] ?? "").trim();
const existing = process.env.QA_CHROMIUM || "";

const report = { video: null, review: null, console: [], bad: [], cleanup: "n/a" };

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

const marker = `QA-avis-${Date.now()}`;

async function dismissOnboarding() {
  const skip = page.getByText("Passer", { exact: true }).first();
  try {
    await skip.waitFor({ state: "visible", timeout: 12000 });
    await skip.click({ timeout: 5000 });
    await page.locator("div.fixed.inset-0.z-40").first().waitFor({ state: "detached", timeout: 8000 });
    return "dismissed";
  } catch {
    return "absent-or-stuck";
  }
}

async function signIn() {
  const headerLogin = page.locator("header").getByRole("button", { name: "Se connecter" });
  if (!(await headerLogin.isVisible().catch(() => false))) return "already signed in";
  await headerLogin.click({ timeout: 8000 });
  await page.locator("#em").waitFor({ state: "visible", timeout: 8000 });
  // Make sure we are on the sign-in mode, not the sign-up mode.
  const signupHeading = page.getByRole("heading", { name: "Créer un compte" });
  if (await signupHeading.isVisible().catch(() => false)) {
    await page.getByRole("button", { name: "Déjà un compte ? Se connecter" }).click();
    await page.locator("#em").waitFor({ state: "visible" });
  }
  await page.fill("#em", QA_EMAIL);
  await page.fill("#pw", QA_PASSWORD);
  await page.locator("form").getByRole("button", { name: /Se connecter/ }).click();
  await page.waitForTimeout(5000);
  const toastText = await page
    .locator("[data-sonner-toast]")
    .allInnerTexts()
    .catch(() => []);
  await page.screenshot({ path: "screenshots/qa-login-debug.png" });
  const stillOpen = await page.locator("#em").isVisible().catch(() => false);
  if (stillOpen) return `FAILED: sheet still open, toasts=${JSON.stringify(toastText)}`;
  return `signed in, toasts=${JSON.stringify(toastText)}`;
}

// ── 1. Home: sign in (needed for the review) ─────────────────────────────────
await page.goto(BASE + "/", { waitUntil: "domcontentloaded", timeout: 60000 });
await page.waitForTimeout(3000);
await dismissOnboarding();
report.auth = await signIn();

// ── 2. Video sound on the immersive feed ─────────────────────────────────────
await page.goto(BASE + "/series", { waitUntil: "domcontentloaded", timeout: 60000 });
await page.waitForTimeout(4000);
const videoTag = page.locator("video").first();
if (await videoTag.isVisible().catch(() => false)) {
  let state = await page.evaluate(() => {
    const v = document.querySelector("video");
    if (!v) return null;
    return { muted: v.muted, volume: v.volume, paused: v.paused, hasMutedAttr: v.hasAttribute("muted") };
  });
  if (state?.paused) {
    // Tap to play (autoplay with sound can be blocked): must start, with sound.
    await videoTag.click().catch(() => {});
    await page.waitForTimeout(900);
    state = await page.evaluate(() => {
      const v = document.querySelector("video");
      return v
        ? { muted: v.muted, volume: v.volume, paused: v.paused, hasMutedAttr: v.hasAttribute("muted") }
        : null;
    });
  }
  const soundButton = await page
    .getByRole("button", { name: "Couper le son" })
    .first()
    .isVisible()
    .catch(() => false);
  report.video = {
    ...state,
    soundToggleVisible: soundButton,
    ok: state !== null && state.muted === false && state.volume === 1 && soundButton,
  };
  await page.screenshot({ path: "screenshots/qa-series-video.png" });
} else {
  report.video = { ok: false, note: "no <video> on /series (empty feed?)" };
}

// ── 3. Reviews: load (400?) then publish ─────────────────────────────────────
await page.goto(BASE + "/explore", { waitUntil: "domcontentloaded", timeout: 60000 });
await page.waitForTimeout(3500);
const firstExp = await page.evaluate(() => {
  const a = document.querySelector('a[href^="/experience/"]');
  return a ? a.getAttribute("href") : null;
});
if (!firstExp) {
  report.review = { ok: false, note: "no experience found on /explore" };
} else {
  const reviews400 = [];
  const watch = (r) => {
    if (r.url().includes("/rest/v1/reviews") && r.status() >= 400) {
      reviews400.push(`${r.status()} ${r.request().method()} ${r.url()}`);
    }
  };
  page.on("response", watch);

  await page.goto(BASE + firstExp, { waitUntil: "domcontentloaded", timeout: 60000 });
  await page.waitForTimeout(3500);

  const listCount = await page.evaluate(
    () => document.body.innerText.split("avis")[0].length,
  );
  await page.screenshot({ path: "screenshots/qa-reviews-before.png" });

  // Publish a real review (we are signed in already).
  const textarea = page.locator("textarea").first();
  let toastText = "";
  if (await textarea.isVisible().catch(() => false)) {
    await textarea.fill(`${marker} — test de publication après correction.`);
    const postResponse = page
      .waitForResponse(
        (r) => r.url().includes("/rest/v1/reviews") && r.request().method() === "POST",
        { timeout: 20000 },
      )
      .catch(() => null);
    await page.getByRole("button", { name: "Publier l'avis" }).click({ timeout: 8000 });
    const res = await postResponse;
    report.review = {
      postStatus: res ? res.status() : "no POST captured",
      postBody: res ? (await res.text().catch(() => "")).slice(0, 300) : null,
    };
    const toast = page.locator("[role='status'], [data-sonner-toast]").first();
    await toast.waitFor({ state: "visible", timeout: 8000 }).catch(() => {});
    toastText = (await toast.textContent().catch(() => "")) || "";
    await page.waitForTimeout(800);
    await page.screenshot({ path: "screenshots/qa-reviews-after.png" });

    // Cleanup: delete the test review with the service role key.
    const rootEnv = "C:/Users/LENOVO/experiences_app/.env";
    const serviceKey = existsSync(rootEnv)
      ? (readFileSync(rootEnv, "utf8").match(/^SUPABASE_SERVICE_ROLE=(.+)$/m)?.[1] ?? "").trim()
      : "";
    if (serviceKey && res) {
      try {
        const body = await res.json();
        const id = body?.id ?? body?.[0]?.id;
        if (id) {
          const del = await fetch(`${SUPABASE_URL}/rest/v1/reviews?id=eq.${id}`, {
            method: "DELETE",
            headers: { apikey: serviceKey, Authorization: `Bearer ${serviceKey}` },
          });
          report.cleanup = `delete ${del.status}`;
        } else {
          report.cleanup = "no review id in POST body";
        }
      } catch (e) {
        report.cleanup = `error: ${String(e).slice(0, 120)}`;
      }
    }

    report.review.toast = toastText.trim();
    report.review.reviews400 = reviews400;
    report.review.ok =
      reviews400.length === 0 &&
      String(report.review.postStatus) === "201" &&
      toastText.includes("publié");
    report.review.marker = marker;
    report.review.textareaSeen = true;
    void listCount;
  } else {
    report.review = {
      ok: false,
      note: "review form not visible (not signed in?)",
      reviews400,
    };
  }
  page.off("response", watch);
}

await browser.close();
console.log(JSON.stringify(report, null, 2));
