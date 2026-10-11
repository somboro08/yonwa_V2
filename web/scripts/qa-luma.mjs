// Capture QA : detail experience, detail event, profil (desktop + mobile).
// Usage : node scripts/qa-luma.mjs http://127.0.0.1:3000
import { chromium } from "playwright";

const base = process.argv[2] ?? "http://127.0.0.1:3000";
const prefix = process.env.QA_PREFIX ?? "luma-";
const exe = process.env.QA_CHROMIUM || undefined;

const browser = await chromium.launch({ headless: true, executablePath: exe });
const errors = [];

async function dismiss(page) {
  for (let i = 0; i < 12; i += 1) {
    const passer = page.getByText("Passer", { exact: true }).first();
    const cont = page.getByText("Continuer", { exact: true }).first();
    if (await passer.isVisible().catch(() => false)) {
      await passer.click({ timeout: 1500 }).catch(() => {});
      await page.waitForTimeout(400);
      continue;
    }
    if (await cont.isVisible().catch(() => false)) {
      await cont.click({ timeout: 1500 }).catch(() => {});
      await page.waitForTimeout(400);
      continue;
    }
    break;
  }
}

async function setup(page) {
  await page.goto(`${base}/`, { waitUntil: "domcontentloaded" });
  await page.evaluate(() => {
    localStorage.setItem(
      "yonwa-web",
      JSON.stringify({ state: { splashSeen: true }, version: 0 }),
    );
  });
}

// Découvre de vrais slugs depuis l'app (Supabase peut remplacer les données locales)
{
  const p = await browser.newPage();
  await setup(p);
  await p.goto(`${base}/`, { waitUntil: "domcontentloaded" });
  await dismiss(p);
  await p.waitForTimeout(5000);
  const homeLinks = await p.evaluate(() => ({
    exp: document.querySelector('[href*="/experience/"]')?.getAttribute("href") ?? null,
    evt: document.querySelector('[href*="/event/"]')?.getAttribute("href") ?? null,
  }));
  console.log("HOME-LINKS", JSON.stringify(homeLinks));
  await p.goto(`${base}/explore`, { waitUntil: "domcontentloaded" });
  await dismiss(p);
  await p.waitForTimeout(4000);
  const exploreLinks = await p.evaluate(() => ({
    exp: document.querySelector('[href*="/experience/"]')?.getAttribute("href") ?? null,
    evt: document.querySelector('[href*="/event/"]')?.getAttribute("href") ?? null,
  }));
  console.log("EXPLORE-LINKS", JSON.stringify(exploreLinks));
  await p.close();
  var found = {
    exp: homeLinks.exp ?? exploreLinks.exp,
    evt: homeLinks.evt ?? exploreLinks.evt,
  };
}

async function shot(url, name, w, h, extra, minLen = 600) {
  const page = await browser.newPage({ viewport: { width: w, height: h } });
  page.on("pageerror", (e) => errors.push(`${name}: ${e.message}`));
  await page.goto(`${base}${url}`, { waitUntil: "domcontentloaded" });
  // Laisse le store s'hydrater (Supabase) : attend un contenu suffisant
  await page.waitForFunction(
    (min) => document.body.innerText.length > min,
    minLen,
    { timeout: 25000 },
  ).catch(() => {});
  await dismiss(page);
  await page.waitForTimeout(1200);
  await dismiss(page);
  await page.waitForTimeout(800);
  if (extra) await extra(page);
  await page.screenshot({ path: `screenshots/${prefix}${name}.png` });
  const info = await page.evaluate(() => ({
    hScroll: document.documentElement.scrollWidth > window.innerWidth + 1,
    textLen: document.body.innerText.length,
    notFound: document.body.innerText.includes("introuvable"),
    twoCol:
      (() => {
        const grids = [...document.querySelectorAll("div")].filter((d) =>
          getComputedStyle(d).display === "grid" &&
          getComputedStyle(d).gridTemplateColumns.split(" ").length >= 2,
        );
        return grids.map((g) => getComputedStyle(g).gridTemplateColumns);
      })(),
  }));
  console.log(name.toUpperCase(), JSON.stringify(info));
  await page.close();
}

const expUrl = found?.exp ?? "/experience/exp-gelede";
const evtUrl = found?.evt ?? "/event/evt-vodoun";

await shot(expUrl, "exp-desktop", 1600, 900);
await shot(expUrl, "exp-mobile", 390, 844);
if (evtUrl) {
  await shot(evtUrl, "evt-desktop", 1600, 900);
  await shot(evtUrl, "evt-mobile", 390, 844);
}
await shot("/profile", "profile-desktop", 1600, 900, null, 100);
await shot("/profile", "profile-mobile", 390, 844, null, 100);

await browser.close();
console.log("errors:", JSON.stringify(errors));
