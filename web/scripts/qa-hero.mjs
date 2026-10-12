// Capture QA : hero réduit + carrousel header (desktop + mobile).
import { chromium } from "playwright";

const base = process.argv[2] ?? "http://127.0.0.1:3000";
const prefix = process.env.QA_PREFIX ?? "hero-";
const exe = process.env.QA_CHROMIUM || undefined;

const browser = await chromium.launch({ headless: true, executablePath: exe });
const errors = [];

async function dismiss(page) {
  for (let i = 0; i < 14; i += 1) {
    const passer = page.getByText("Passer", { exact: true }).first();
    const cont = page.getByText("Continuer", { exact: true }).first();
    if (await passer.isVisible().catch(() => false)) {
      await passer.click({ timeout: 1500 }).catch(() => {});
      await page.waitForTimeout(350);
      continue;
    }
    if (await cont.isVisible().catch(() => false)) {
      await cont.click({ timeout: 1500 }).catch(() => {});
      await page.waitForTimeout(350);
      continue;
    }
    break;
  }
}

async function shot(name, w, h, waitMs = 0) {
  const page = await browser.newPage({ viewport: { width: w, height: h } });
  page.on("pageerror", (e) => errors.push(`${name}: ${e.message}`));
  await page.goto(`${base}/`, { waitUntil: "domcontentloaded" });
  await page.evaluate(() => {
    localStorage.setItem(
      "yonwa-web",
      JSON.stringify({ state: { splashSeen: true }, version: 0 }),
    );
  });
  await page.goto(`${base}/`, { waitUntil: "domcontentloaded" });
  await page.waitForFunction(() => document.body.innerText.length > 800, null, { timeout: 25000 }).catch(() => {});
  await dismiss(page);
  if (waitMs) await page.waitForTimeout(waitMs);
  await page.screenshot({ path: `screenshots/${prefix}${name}.png` });
  const info = await page.evaluate(() => {
    const hero = document.querySelector("[data-hero-section]");
    const r = hero?.getBoundingClientRect();
    return {
      heroH: r ? Math.round(r.height) : null,
      heroH1: !!hero?.querySelector("h1"),
      carousel: !!document.querySelector('[aria-live="polite"]'),
      carouselText: document.querySelector('[aria-live="polite"]')?.innerText ?? null,
      hasDecouvrir: document.body.innerText.includes("Découvrir"),
      hasToutExplorer: document.body.innerText.includes("Tout explorer"),
      hScroll: document.documentElement.scrollWidth > window.innerWidth + 1,
    };
  });
  console.log(name.toUpperCase(), JSON.stringify(info));
  await page.close();
}

await shot("home-top", 1600, 900);
await shot("home-top-slide2", 1600, 900, 4500);
await shot("home-mobile", 390, 844);

await browser.close();
console.log("errors:", JSON.stringify(errors));
