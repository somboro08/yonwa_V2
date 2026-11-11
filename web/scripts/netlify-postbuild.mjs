// Netlify post-build: remove untransformed HTML templates so Nitro SSR handles
// the request instead of serving a page that points at /src/main.tsx.
import { existsSync, readFileSync, rmSync } from "node:fs";
import { join, dirname } from "node:path";
import { fileURLToPath } from "node:url";

const DIST = join(dirname(fileURLToPath(import.meta.url)), "..", "dist");
const CANDIDATES = ["index.html", "explore/index.html", "series/index.html"];
const MARKER = "/src/main.tsx";

let removed = 0;
for (const rel of CANDIDATES) {
  const file = join(DIST, rel);
  if (!existsSync(file)) continue;
  const content = readFileSync(file, "utf8");
  if (content.includes(MARKER)) {
    rmSync(file);
    removed += 1;
    console.log(`[postbuild] removed untransformed template: ${rel} -> SSR`);
  } else {
    console.log(`[postbuild] kept prerendered page: ${rel}`);
  }
}
console.log(`[postbuild] complete, removed ${removed} file(s).`);
