// Netlify post-build: remove only untransformed Vite HTML templates.
// TanStack Start/Nitro can emit client assets under dist/client as well as
// dist itself. Checking only dist/index.html misses nested template copies;
// those templates still reference /src/main.tsx, which is not a deployable
// browser asset and can produce a blank page when served instead of SSR.
//
// Valid prerendered HTML is kept: it no longer contains the source-entry
// marker. The scan is recursive but strictly confined to this app's dist/.
import { existsSync, readdirSync, readFileSync, rmSync } from "node:fs";
import { join, dirname, relative } from "node:path";
import { fileURLToPath } from "node:url";

const DIST = join(dirname(fileURLToPath(import.meta.url)), "..", "dist");
const MARKER = "/src/main.tsx";

function findHtmlFiles(directory) {
  if (!existsSync(directory)) return [];
  const files = [];
  for (const entry of readdirSync(directory, { withFileTypes: true })) {
    const absolutePath = join(directory, entry.name);
    if (entry.isDirectory()) {
      files.push(...findHtmlFiles(absolutePath));
    } else if (entry.isFile() && entry.name.toLowerCase().endsWith(".html")) {
      files.push(absolutePath);
    }
  }
  return files;
}

if (!existsSync(DIST)) {
  console.log("[postbuild] dist directory not found; nothing to clean.");
} else {
  let removed = 0;
  let kept = 0;

  for (const file of findHtmlFiles(DIST)) {
    const html = readFileSync(file, "utf8");
    const rel = relative(DIST, file).split(String.fromCharCode(92)).join("/");
    if (html.includes(MARKER)) {
      rmSync(file);
      removed += 1;
      console.log(`[postbuild] removed untransformed HTML template: ${rel}`);
    } else {
      kept += 1;
      console.log(`[postbuild] kept rendered/prerendered HTML: ${rel}`);
    }
  }

  console.log(`[postbuild] complete: removed ${removed}, kept ${kept} HTML file(s).`);
}
