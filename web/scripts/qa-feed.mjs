// Capture QA : section Créations d'artisans sur la home (desktop + mobile).
import { chromium } from "playwright";

const base = process.argv[2] ?? "http://127.0.0.1:3000";
const prefix = process.env.QA_PREFIX ?? "feed-";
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

async function shot(name, w, h) {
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
  // Scrolle jusqu'à la section feed et capture
  await page.getByText("Créations d'artisans").first().waitFor({ timeout: 20000 }).catch(() => {});
  await page.evaluate(() => {
    document.querySelector('[aria-label="Créations des artisans"]')?.scrollIntoView({ block: "start" });
  });
  await page.waitForTimeout(2500);
  await dismiss(page);
  await page.screenshot({ path: `screenshots/${prefix}${name}.png` });
  const info = await page.evaluate(() => ({
    hasFeedTitle: document.body.innerText.includes("Créations d'artisans"),
    hasOldBanner: document.body.innerText.includes("Séries & Galeries"),
    feedCards: document.querySelector('[aria-label="Créations des artisans"]')?.querySelectorAll("button").length ?? -1,
    hScroll: document.documentElement.scrollWidth > window.innerWidth + 1,
  }));
  console.log(name.toUpperCase(), JSON.stringify(info));
  await page.close();
}

await shot("feed-desktop", 1600, 900);
await shot("feed-mobile", 390, 844);

await browser.close();
console.log("errors:", JSON.stringify(errors));
