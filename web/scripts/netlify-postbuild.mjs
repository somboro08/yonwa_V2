// Post-build Netlify : supprime les copies du template HTML non transformé.
// Contexte : le build (TanStack Start + Nitro) dépose dans dist/ des
// index.html identiques au template source (référence /src/main.tsx qui
// n'existe pas dans dist, <div id="app"> vide). Servis en statique, ils
// affichent une page blanche et masquent la fonction SSR (preferStatic).
// On ne supprime un fichier QUE s'il contient le marqueur /src/main.tsx :
// un vrai pré-rendu est toujours conservé.
import { existsSync, readFileSync, rmSync } from "node:fs";
import { join, dirname } from "node:path";
import { fileURLToPath } from "node:url";

const DIST = join(dirname(fileURLToPath(import.meta.url)), "..", "dist");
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
console.log(`[postbuild] terminé, ${removed} fichier(s) supprimé(s).`);
