// Netlify post-build: remove only untransformed Vite HTML templates.
// TanStack Start/Nitro can emit client assets under dist/client as well as
// dist itself. Checking only dist/index.html misses nested template copies;
// those templates still reference /src/main.tsx, which is not a deployable
// browser asset and can produce a blank page when served instead of SSR.
//
// Valid prerendered HTML is kept: it no longer contains the source-entry
// marker. The scan is recursive but strictly confined to this app's dist/.
import { copyFileSync, existsSync, mkdirSync, readdirSync, readFileSync, rmSync } from "node:fs";
import { join, dirname, relative } from "node:path";
import { fileURLToPath } from "node:url";

const SCRIPT_DIR = dirname(fileURLToPath(import.meta.url));
const DIST = join(SCRIPT_DIR, "..", "dist");
const ADMIN_SOURCE = join(SCRIPT_DIR, "..", "..", "admin");
const ADMIN_DESTINATION = join(DIST, "admin");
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

if (!existsSync(join(ADMIN_SOURCE, "index.html"))) {
  throw new Error(`[postbuild] admin/index.html not found: ${ADMIN_SOURCE}`);
}
mkdirSync(ADMIN_DESTINATION, { recursive: true });
copyFileSync(join(ADMIN_SOURCE, "index.html"), join(ADMIN_DESTINATION, "index.html"));
copyFileSync(join(ADMIN_SOURCE, "styles.css"), join(ADMIN_DESTINATION, "styles.css"));
console.log("[postbuild] published standalone admin at dist/admin/ (index + styles only).");
