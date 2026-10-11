#!/usr/bin/env node
/** Quick render diagnostic: dump console output, failed responses and body text. */
import { chromium } from "playwright";

const BASE = process.argv[2] || "http://127.0.0.1:3000";
const PATH = process.argv[3] || "/";
const existing = process.env.QA_CHROMIUM || "";

const browser = await chromium.launch({
  headless: true,
  args: ["--no-sandbox", "--disable-dev-shm-usage"],
  ...(existing ? { executablePath: existing } : {}),
});
const page = await browser.newPage({ viewport: { width: 1280, height: 900 } });
const consoleAll = [];
const bad = [];
page.on("console", (m) => consoleAll.push(`[${m.type()}] ${m.text()}`));
page.on("pageerror", (e) => consoleAll.push(`[pageerror] ${e.message}`));
page.on("response", (r) => {
  if (r.status() >= 400) bad.push(`${r.status()} ${r.request().method()} ${r.url()}`);
});
page.on("requestfailed", (r) => bad.push(`FAILED ${r.url()} :: ${r.failure()?.errorText}`));

const resp = await page.goto(BASE + PATH, { waitUntil: "domcontentloaded", timeout: 60000 });
await page.waitForTimeout(8000);
const text = await page.locator("body").innerText().catch(() => "(none)");
const htmlLen = await page.evaluate(() => document.getElementById("app")?.innerHTML.length ?? -1);

console.log(`status=${resp?.status()} appInnerHTMLLen=${htmlLen}`);
console.log(`bodyTextLen=${text.length}`);
console.log(`bodyText=${JSON.stringify(text.slice(0, 400))}`);
console.log("---- console ----");
for (const c of consoleAll.slice(0, 60)) console.log(c);
console.log("---- bad responses ----");
for (const b of bad.slice(0, 40)) console.log(b);

await page.screenshot({ path: "screenshots/qa-diag.png" });
await browser.close();
