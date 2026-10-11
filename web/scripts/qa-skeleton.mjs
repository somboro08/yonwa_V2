/** Capture l'état skeleton du catalogue au tout premier rendu (retour visiteur). */
import { chromium } from "playwright";

const BASE = process.argv[2] || "http://127.0.0.1:8085";
const exe = process.env.QA_CHROMIUM || "";
const PREFIX = process.env.QA_PREFIX || "";

const browser = await chromium.launch({
  headless: true,
  args: ["--no-sandbox", "--disable-dev-shm-usage"],
  ...(exe ? { executablePath: exe } : {}),
});
const page = await browser.newPage({ viewport: { width: 1600, height: 900 } });
await page.addInitScript(() => {
  localStorage.setItem(
    "yonwa-web",
    JSON.stringify({ state: { splashSeen: true, onboardingDone: true, theme: "light" }, version: 0 }),
  );
});
await page.goto(BASE + "/", { waitUntil: "domcontentloaded", timeout: 60000 });
// Des captures rapprochées pour attraper l'état de chargement.
for (const ms of [180, 420]) {
  await page.waitForTimeout(ms === 180 ? 180 : 240);
  await page
    .screenshot({ path: `screenshots/${PREFIX}qa-skeleton-${ms}ms.png`, animations: "disabled" })
    .catch(() => {});
}
// État final : le catalogue hydraté remplace les skeletons.
await page.waitForTimeout(2500);
const probe = await page.evaluate(() => {
  const skeletons = document.querySelectorAll("[aria-hidden]").length;
  const cards = document.querySelectorAll("main a[href^='/experience/']").length;
  return { skeletonBlocks: skeletons, experienceLinks: cards };
});
await page.screenshot({ path: `screenshots/${PREFIX}qa-skeleton-loaded.png`, animations: "disabled" });
console.log(JSON.stringify(probe));
await browser.close();
