// Post-build Netlify : supprime les copies du template HTML non transformé.
// Contexte : le build (TanStack Start + Nitro) dépose dans dist/ des
// index.html identiques au template source (référence /src/main.tsx qui
// n'existe pas dans dist, <div id="app"> vide). Servis en statique, ils
// affichent une page blanche et masquent la fonction SSR (preferStatic).
// On ne supprime un fichier QUE s'il contient le marqueur /src/main.tsx :
// un vrai pré-rendu est toujours conservé.
import { cpSync, existsSync, readFileSync, rmSync } from "node:fs";
import { join, dirname } from "node:path";
import { fileURLToPath } from "node:url";

const SCRIPT_DIR = dirname(fileURLToPath(import.meta.url));
const DIST = join(SCRIPT_DIR, "..", "dist");
const ADMIN_SOURCE = join(SCRIPT_DIR, "..", "..", "admin");
const ADMIN_DESTINATION = join(DIST, "admin");
const CANDIDATES = ["index.html", "explore/index.html", "series/index.html"];
const MARKER = "/src/main.tsx";

let removed = 0;
for (const rel of CANDIDATES) {
  const file = join(DIST, rel);
  let content = "";
  try {
    if (!existsSync(file)) continue;
    content = readFileSync(file, "utf8");
  } catch {
    continue;
  }
  if (content.includes(MARKER)) {
    rmSync(file);
    removed += 1;
    console.log(`[postbuild] gabarit non transformé supprimé : ${rel} -> rendu SSR`);
  } else {
    console.log(`[postbuild] conservé (pré-rendu valide) : ${rel}`);
  }
}

// L'administration est un site statique indépendant du bundle React.
// On la copie après le build afin de la publier sur le même domaine sous /admin/.
if (!existsSync(join(ADMIN_SOURCE, "index.html"))) {
  throw new Error(`[postbuild] admin/index.html introuvable : ${ADMIN_SOURCE}`);
}
cpSync(ADMIN_SOURCE, ADMIN_DESTINATION, { recursive: true, force: true });
console.log("[postbuild] administration publiée dans dist/admin/");

console.log(`[postbuild] terminé, ${removed} fichier(s) supprimé(s).`);
