#!/usr/bin/env node
/** Home page render QA: desktop + mobile screenshots, console and network report. */
import { chromium } from "playwright";

const BASE = process.argv[2] || "http://127.0.0.1:3000";
const PATHNAME = process.argv[3] || "/";
const existing = process.env.QA_CHROMIUM || "";
const PREFIX = process.env.QA_PREFIX || "";

const browser = await chromium.launch({
  headless: true,
  args: ["--no-sandbox", "--disable-dev-shm-usage"],
  ...(existing ? { executablePath: existing } : {}),
});

const viewports = [
  { name: "desktop", width: 1600, height: 900 },
  { name: "mobile", width: 390, height: 844 },
];

const report = { viewports: {} };

for (const vp of viewports) {
  const page = await browser.newPage({ viewport: { width: vp.width, height: vp.height } });
  page.setDefaultTimeout(60000);
  // Freeze the hero auto-advance so slide assertions are deterministic.
  await page.emulateMedia({ reducedMotion: "reduce" });
  const consoleAll = [];
  const bad = [];
  page.on("console", (m) => {
    if (m.type() === "error" || m.type() === "warning") consoleAll.push(`[${m.type()}] ${m.text()}`);
  });
  page.on("pageerror", (e) => consoleAll.push(`[pageerror] ${e.message}`));
  page.on("response", (r) => {
    if (r.status() >= 400) bad.push(`${r.status()} ${r.request().method()} ${r.url()}`);
  });
  page.on("requestfailed", (r) => bad.push(`FAILED ${r.url()} :: ${r.failure()?.errorText}`));

  const resp = await page.goto(BASE + PATHNAME, { waitUntil: "domcontentloaded", timeout: 60000 });
  await page.waitForTimeout(3500);

  // The splash (z-50) covers the first-visit onboarding (z-40): wait for the
  // splash to lift, then dismiss onboarding so the hero is not dimmed.
  const skip = page.getByText("Passer", { exact: true }).first();
  let onboarding = "absent";
  try {
    await skip.waitFor({ state: "visible", timeout: 15000 });
    await skip.click({ timeout: 5000 });
    await page
      .locator("div.fixed.inset-0.z-40")
      .first()
      .waitFor({ state: "detached", timeout: 10000 });
    onboarding = "dismissed";
  } catch (error) {
    onboarding = `still open: ${String(error).slice(0, 120)}`;
  }
  await page.evaluate(() => window.scrollTo(0, 0));
  await page.waitForTimeout(400);

  const metrics = await page.evaluate(() => {
    const doc = document.documentElement;
    const hero = document.querySelector("main section");
    const header = document.querySelector("header");
    const heroBox = hero?.getBoundingClientRect();
    const headerBox = header?.getBoundingClientRect();
    const aside = document.querySelector("aside");
    const bodyText = document.body.innerText;
    return {
      heroHeight: heroBox ? Math.round(heroBox.height) : null,
      heroTop: heroBox ? Math.round(heroBox.top) : null,
      heroWidth: heroBox ? Math.round(heroBox.width) : null,
      headerTop: headerBox ? Math.round(headerBox.top) : null,
      headerHeight: headerBox ? Math.round(headerBox.height) : null,
      asideWidth: aside ? Math.round(aside.getBoundingClientRect().width) : null,
      hScroll: doc.scrollWidth > doc.clientWidth ? doc.scrollWidth - doc.clientWidth : 0,
      textLen: bodyText.length,
      hasHeadline: bodyText.includes("en gestes"),
      sidebarLabels: [...document.querySelectorAll("aside a, aside button")]
        .map((n) => (n.textContent || "").trim())
        .filter(Boolean),
      activeNav: [...document.querySelectorAll("aside a")]
        .filter((n) => getComputedStyle(n).backgroundColor !== "rgba(0, 0, 0, 0)")
        .map((n) => (n.textContent || "").trim()),
      sectionOrder: [...document.querySelectorAll("main h2, main h3")]
        .map((n) => (n.textContent || "").trim())
        .slice(0, 6),
    };
  });

  await page.screenshot({
    path: `screenshots/${PREFIX}qa-home-${vp.name}.png`,
    fullPage: false,
    timeout: 60000,
    animations: "disabled",
  });

  // Header pinning: once the hero is scrolled past, the header must stay
  // visible and switch to the standard solid header style.
  await page.evaluate((y) => window.scrollTo(0, y), Math.round((metrics.heroHeight ?? 600) + 260));
  await page.waitForTimeout(800);
  const headerAfterScroll = await page.evaluate(() => {
    const h = document.querySelector("header");
    const r = h?.getBoundingClientRect();
    const cs = h ? getComputedStyle(h) : null;
    return {
      position: cs?.position ?? null,
      top: r ? Math.round(r.top) : null,
      bg: cs?.backgroundColor ?? null,
      borderBottom: cs?.borderBottomWidth ?? null,
      visibleAtTop: r ? r.top >= 0 && r.top < 120 : false,
    };
  });
  await page.screenshot({
    path: `screenshots/${PREFIX}qa-home-${vp.name}-scrolled.png`,
    fullPage: false,
    timeout: 60000,
    animations: "disabled",
  });
  await page.evaluate(() => window.scrollTo(0, 0));
  await page.waitForTimeout(500);

  // Interactive check: switch hero slide, confirm the second background paints.
  let slideSwitch = "skipped";
  if (vp.name === "desktop" && onboarding === "dismissed") {
    const dots = page.locator("main section button[aria-label^='Diapositive']");
    const count = await dots.count().catch(() => 0);
    if (count >= 2) {
      await dots.nth(1).click({ timeout: 8000 });
      await page.waitForTimeout(900);
      slideSwitch = await page.evaluate(() => {
        const slides = [...document.querySelectorAll("main section > div[aria-hidden]")];
        const dots = [...document.querySelectorAll("main section button[aria-label^='Diapositive']")];
        return {
          slides: slides.length,
          activeDot: dots.findIndex((d) => d.getAttribute("aria-current") === "true"),
        };
      });
      await page.screenshot({
        path: `screenshots/${PREFIX}qa-home-${vp.name}-slide2.png`,
        fullPage: false,
        timeout: 60000,
        animations: "disabled",
      });
      await dots.nth(0).click();
      await page.waitForTimeout(500);
    } else {
      slideSwitch = `only ${count} indicators`;
    }
  } else if (vp.name === "desktop") {
    slideSwitch = "skipped: onboarding not dismissed";
  }

  // Dark mode pass (desktop only): the sidebar and overlay header must stay legible.
  if (vp.name === "desktop") {
    const theme = page.getByRole("button", { name: "Thème" }).first();
    if (await theme.isVisible().catch(() => false)) {
      await theme.click({ timeout: 5000 }).catch(() => {});
      await page.waitForTimeout(700);
      await page.screenshot({
        path: `screenshots/${PREFIX}qa-home-desktop-dark.png`,
        fullPage: false,
        timeout: 60000,
        animations: "disabled",
      });
      await theme.click({ timeout: 5000 }).catch(() => {});
      await page.waitForTimeout(500);
    }
  }

  report.viewports[vp.name] = {
    status: resp?.status(),
    onboarding,
    metrics,
    headerAfterScroll,
    slideSwitch,
    console: consoleAll.slice(0, 30),
    bad: bad.slice(0, 20),
  };
  await page.close();
}

await browser.close();
console.log(JSON.stringify(report, null, 2));
