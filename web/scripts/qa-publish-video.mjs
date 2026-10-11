#!/usr/bin/env node
/**
 * QA harness: sign in as a test artisan and publish a video through the
 * real UI, capturing console errors, backend responses and toast messages.
 *
 * Usage: node scripts/qa-publish-video.mjs [baseUrl] [videoPath]
 */
import { mkdirSync, writeFileSync } from "node:fs";
import { join } from "node:path";
import { chromium } from "playwright";

const BASE = process.argv[2] || "http://127.0.0.1:3000";
const VIDEO = process.argv[3] || join(process.env.TEMP || "/tmp", "sample.mp4");
const EMAIL = process.env.QA_EMAIL || "qa.artisan.1153591368@gmail.com";
const PASSWORD = process.env.QA_PASSWORD || "Passw0rd!qa123";

const OUT_DIR = join(process.cwd(), "screenshots");
mkdirSync(OUT_DIR, { recursive: true });

const log = [];
const note = (m) => {
  log.push(m);
  console.log(m);
};

// Reuse the Chromium build already present in the Playwright cache when the
// pinned revision differs from the installed package.
const existingChromium = process.env.QA_CHROMIUM || "";
const browser = await chromium.launch({
  headless: true,
  args: ["--no-sandbox", "--disable-dev-shm-usage"],
  ...(existingChromium ? { executablePath: existingChromium } : {}),
});
const context = await browser.newContext({ viewport: { width: 1280, height: 900 } });

// Skip splash + onboarding so the harness reaches the app directly.
await context.addInitScript(() => {
  window.localStorage.setItem(
    "yonwa-web",
    JSON.stringify({
      state: {
        theme: "light",
        onboardingDone: true,
        splashSeen: true,
        interests: [],
        preferredCity: "all",
        travelStyle: "solo",
        chat: [],
      },
      version: 0,
    }),
  );
});

// Simulate a non-secure origin (plain HTTP on a LAN address), where
// `crypto.randomUUID` does not exist — the exact environment that used to
// break the publish button.
if (process.env.QA_NO_RANDOMUUID === "1") {
  await context.addInitScript(() => {
    delete Crypto.prototype.randomUUID;
    if (typeof crypto.randomUUID === "function") delete crypto.randomUUID;
  });
}

const page = await context.newPage();
const consoleErrors = [];
const consoleWarnings = [];
const pageErrors = [];
const backend = [];
const failedRequests = [];

page.on("console", (msg) => {
  if (msg.type() === "error") consoleErrors.push(msg.text());
  if (msg.type() === "warning") consoleWarnings.push(msg.text());
});
page.on("pageerror", (err) => pageErrors.push(String(err?.message || err)));
page.on("requestfailed", (req) => failedRequests.push(`${req.method()} ${req.url()} :: ${req.failure()?.errorText}`));
page.on("response", async (res) => {
  const url = res.url();
  if (url.includes("/storage/v1/") || url.includes("/rest/v1/immersive") || url.includes("/auth/v1/")) {
    let body = "";
    try {
      const ct = res.headers()["content-type"] || "";
      if (ct.includes("json")) body = (await res.text()).slice(0, 500);
    } catch {}
    backend.push(`${res.request().method()} ${url.replace(BASE, "")} -> ${res.status()} ${body}`);
  }
});

async function toasts() {
  return page.locator("[data-sonner-toast]").allInnerTexts().catch(() => []);
}

try {
  note(`goto ${BASE}/publish`);
  await page.goto(`${BASE}/publish`, { waitUntil: "domcontentloaded", timeout: 45000 });
  await page.waitForTimeout(3000);
  // Dismiss the onboarding overlay when it appears.
  const skip = page.getByRole("button", { name: "Passer" }).first();
  if (await skip.count()) {
    await skip.click().catch(() => {});
    await page.waitForTimeout(600);
  }
  await page.screenshot({ path: join(OUT_DIR, "qa-01-publish-anon.png") });

  // ── Sign in ─────────────────────────────────────────────────────────────
  const signInBtn = page.getByRole("button", { name: "Se connecter" }).first();
  if (await signInBtn.count()) {
    await signInBtn.click();
    await page.waitForTimeout(800);
    await page.fill("#em", EMAIL);
    await page.fill("#pw", PASSWORD);
    await page.screenshot({ path: join(OUT_DIR, "qa-02-login.png") });
    await page.locator("form button[type=submit]").first().click();
    await page.waitForTimeout(4000);
    note(`toasts after login: ${JSON.stringify(await toasts())}`);
    await page.screenshot({ path: join(OUT_DIR, "qa-03-after-login.png") });
  } else {
    note("no sign-in button found (already signed in?)");
  }

  // ── Profile: media manager ─────────────────────────────────────────────
  await page.goto(`${BASE}/profile`, { waitUntil: "domcontentloaded" });
  await page.waitForTimeout(3500);
  const skip2 = page.getByRole("button", { name: "Passer" }).first();
  if (await skip2.count()) {
    await skip2.click().catch(() => {});
    await page.waitForTimeout(600);
  }
  await page.screenshot({ path: join(OUT_DIR, "qa-04-profile.png"), fullPage: true });
  const bodyProfile = await page.locator("body").innerText();
  note(`profile has manager: ${bodyProfile.includes("Gestion des Contenus Médias")}`);

  const openBtn = page.getByRole("button", { name: "Publier du Contenu" }).first();
  if (!(await openBtn.count())) throw new Error("manager open button not found");
  await openBtn.click();
  await page.waitForTimeout(800);
  await page.screenshot({ path: join(OUT_DIR, "qa-05-dialog.png") });

  // ── Pick a video ───────────────────────────────────────────────────────
  await page.setInputFiles('input[type="file"][accept*="video"]', VIDEO);
  await page.waitForTimeout(2500);
  const previewInfo = await page.evaluate(() => {
    const v = document.querySelector("video");
    if (!v) return { present: false };
    return { present: true, src: (v.src || "").slice(0, 80), readyState: v.readyState, error: v.error?.message ?? null, networkState: v.networkState };
  });
  note(`video preview: ${JSON.stringify(previewInfo)}`);
  await page.screenshot({ path: join(OUT_DIR, "qa-06-video-selected.png") });

  // ── Title + submit ─────────────────────────────────────────────────────
  await page.fill('input[placeholder*="façonnage"]', "QA vidéo artisan");
  const submit = page.getByRole("button", { name: /Publier maintenant/ }).first();
  await submit.click();

  // Wait for the network to settle on the publish call.
  for (let i = 0; i < 40; i++) {
    await page.waitForTimeout(500);
    const t = await toasts();
    if (t.some((x) => /succès|Erreur|impossible|Connecte|profil/i.test(x))) break;
  }
  const finalToasts = await toasts();
  note(`toasts after publish: ${JSON.stringify(finalToasts)}`);
  await page.screenshot({ path: join(OUT_DIR, "qa-07-after-publish.png"), fullPage: true });

  // ── Does it survive a reload? ──────────────────────────────────────────
  await page.goto(`${BASE}/profile`, { waitUntil: "domcontentloaded" });
  await page.waitForTimeout(3000);
  await page.screenshot({ path: join(OUT_DIR, "qa-08-profile-after-reload.png"), fullPage: true });
  const afterReload = await page.locator("body").innerText();
  note(`content visible after reload: ${afterReload.includes("QA vidéo artisan")}`);
} catch (err) {
  note(`FATAL: ${String(err?.message || err)}`);
  await page.screenshot({ path: join(OUT_DIR, "qa-99-failure.png"), fullPage: true }).catch(() => {});
}

const verdict = { log, backend, consoleErrors, consoleWarnings, pageErrors, failedRequests };
writeFileSync(join(OUT_DIR, "qa-publish-video.json"), JSON.stringify(verdict, null, 2));
console.log("\n===== BACKEND CALLS =====");
for (const b of backend) console.log(b);
console.log("===== CONSOLE ERRORS =====");
for (const c of consoleErrors) console.log(c);
console.log("===== CONSOLE WARNINGS =====");
for (const w of consoleWarnings) console.log(w);
console.log("===== PAGE ERRORS =====");
for (const e of pageErrors) console.log(e);
console.log("===== FAILED REQUESTS =====");
for (const f of failedRequests) console.log(f);

await browser.close();
