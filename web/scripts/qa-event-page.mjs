#!/usr/bin/env node
/**
 * QA harness: open a real event page and capture everything the artisan's
 * console reported — warnings (the `//` route match), errors, 404s, final URL.
 *
 * Usage: node scripts/qa-event-page.mjs [baseUrl]
 */
import { mkdirSync, writeFileSync, readFileSync, existsSync } from "node:fs";
import { join } from "node:path";
import { createClient } from "@supabase/supabase-js";
import { chromium } from "playwright";

const BASE = process.argv[2] || "http://127.0.0.1:3000";
const OUT_DIR = join(process.cwd(), "screenshots");
mkdirSync(OUT_DIR, { recursive: true });

function readEnvFile(path) {
  const out = {};
  if (!existsSync(path)) return out;
  for (const line of readFileSync(path, "utf8").split(/\r?\n/)) {
    const m = line.match(/^\s*([A-Z0-9_]+)\s*=\s*(.*)\s*$/);
    if (m) out[m[1]] = m[2].replace(/^["']|["']$/g, "");
  }
  return out;
}

const env = { ...readEnvFile(new URL("../.env", import.meta.url).pathname.replace(/^\//, "")), ...process.env };
const URL_ = env.VITE_SUPABASE_URL;
const ANON = env.VITE_SUPABASE_ANON_KEY;

const log = [];
const note = (m) => {
  log.push(m);
  console.log(m);
};

let eventId = process.env.QA_EVENT_ID || null;
let eventTitle = "";
if (URL_ && ANON && !eventId) {
  const sb = createClient(URL_, ANON);
  const { data, error } = await sb.from("events").select("id, title").order("created_at", { ascending: false }).limit(1);
  if (error) note(`events query error: ${error.message}`);
  else if (data && data.length) {
    eventId = data[0].id;
    eventTitle = data[0].title;
  }
}
note(`event: ${eventTitle} (${eventId})`);

const existingChromium = process.env.QA_CHROMIUM || "";
const browser = await chromium.launch({
  headless: true,
  args: ["--no-sandbox", "--disable-dev-shm-usage"],
  ...(existingChromium ? { executablePath: existingChromium } : {}),
});
const context = await browser.newContext({ viewport: { width: 1280, height: 900 } });
await context.addInitScript(() => {
  window.localStorage.setItem(
    "yonwa-web",
    JSON.stringify({
      state: { theme: "light", onboardingDone: true, splashSeen: true, interests: [], preferredCity: "all", travelStyle: "solo", chat: [] },
      version: 0,
    }),
  );
});

const page = await context.newPage();
const errors = [];
const warnings = [];
const notFound = [];
const pageErrors = [];

page.on("console", (msg) => {
  if (msg.type() === "error") errors.push(`${msg.text()} @ ${msg.location()?.url || "?"}:${msg.location()?.lineNumber ?? "?"}`);
  if (msg.type() === "warning") warnings.push(`${msg.text()} @ ${msg.location()?.url || "?"}`);
});
page.on("pageerror", (err) => pageErrors.push(String(err?.message || err)));
page.on("response", (res) => {
  if (res.status() === 404) notFound.push(`${res.request().method()} ${res.url()}`);
});

try {
  const targets = process.argv[3] ? process.argv[3].split(",") : ["/explore"];
  for (const target of targets) {
    note(`goto ${BASE}${target}`);
    await page.goto(`${BASE}${target}`, { waitUntil: "domcontentloaded", timeout: 45000 });
    await page.waitForTimeout(3500);
    note(`final url: ${page.url()}`);
    const skip = page.getByRole("button", { name: "Passer" }).first();
    if (await skip.count()) {
      await skip.click().catch(() => {});
      await page.waitForTimeout(600);
    }
    const slug = target.replace(/[^a-z0-9]+/gi, "-");
    await page.screenshot({ path: join(OUT_DIR, `qa-event${slug}.png`), fullPage: true });
    const text = await page.locator("body").innerText();
    note(`body length on ${target}: ${text.length}`);
  }
} catch (err) {
  note(`FATAL: ${String(err?.message || err)}`);
}

const verdict = { log, errors, warnings, notFound, pageErrors, finalUrl: page.url() };
writeFileSync(join(OUT_DIR, "qa-event-page.json"), JSON.stringify(verdict, null, 2));
console.log("\n===== WARNINGS =====");
for (const w of warnings) console.log(w);
console.log("===== ERRORS =====");
for (const e of errors) console.log(e);
console.log("===== 404 =====");
for (const n of notFound) console.log(n);
console.log("===== PAGE ERRORS =====");
for (const p of pageErrors) console.log(p);

await browser.close();
