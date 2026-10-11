#!/usr/bin/env node
/** Focused debug: why does the immersive video stay paused? */
import { chromium } from "playwright";

const BASE = process.argv[2] || "http://127.0.0.1:3000";
const existing = process.env.QA_CHROMIUM || "";

const browser = await chromium.launch({
  headless: true,
  args: ["--no-sandbox", "--disable-dev-shm-usage"],
  ...(existing ? { executablePath: existing } : {}),
});
const page = await browser.newPage({ viewport: { width: 1440, height: 900 } });
const failures = [];
const responses = [];
page.on("requestfailed", (r) => failures.push(`${r.url()} :: ${r.failure()?.errorText}`));
page.on("response", (r) => {
  if (r.url().includes(".mp4") || r.url().includes("/storage/v1/object/")) {
    responses.push(`${r.status()} ${r.url().slice(0, 140)}`);
  }
});

await page.goto(BASE + "/series", { waitUntil: "domcontentloaded", timeout: 60000 });
await page.waitForTimeout(5000);

const probe = async () =>
  page.evaluate(() => {
    const v = document.querySelector("video");
    if (!v) return null;
    return {
      src: (v.currentSrc || v.src || "").slice(0, 140),
      readyState: v.readyState,
      networkState: v.networkState,
      err: v.error ? { code: v.error.code, message: v.error.message } : null,
      paused: v.paused,
      muted: v.muted,
      volume: v.volume,
      duration: v.duration,
      currentTime: v.currentTime,
      overlayVisible: !!document.querySelector('button[aria-label="Lire la vidéo"]'),
    };
  });

const before = await probe();

// Explicit gesture: press the tap-to-play overlay (or the video itself).
const clicked = await page.evaluate(async () => {
  const overlay = document.querySelector('button[aria-label="Lire la vidéo"]');
  const v = document.querySelector("video");
  if (!v) return "no video";
  let error = null;
  try {
    await v.play();
  } catch (e) {
    error = String(e);
  }
  void overlay;
  return { attempted: true, error };
});
await page.waitForTimeout(1500);
const after = await probe();

console.log(JSON.stringify({ before, clicked, after, failures, responses }, null, 2));
await browser.close();
