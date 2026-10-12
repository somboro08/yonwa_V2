import { readdirSync } from "node:fs";
import { join } from "node:path";
import type { Plugin } from "vite";
import { defineConfig, loadEnv } from "vite";
import viteReact from "@vitejs/plugin-react";
import tailwindcss from "@tailwindcss/vite";
// @ts-expect-error JS plugin alongside the TS vite config
import { appEnvPlugin } from "./scripts/app-env-plugin.mjs";
import { isMigrationFile } from "./scripts/migration-plan.mjs";
import { nitro } from "nitro/vite";

/** The files `src/lib/db.ts` globs — same directory, same non-recursive scope. */
function hasGlobbedMigrations(root: string): boolean {
  try {
    return readdirSync(join(root, "migrations")).some(isMigrationFile);
  } catch {
    return false;
  }
}

/**
 * Finish PGLite bootstrap during dev-server setup (before traffic). Vite awaits
 * async `configureServer` hooks. Production: `src/lib/db` kicks `ensureDbReady`
 * on import.
 *
 * Vite awaiting the hook puts this on time-to-first-render, so an app with no
 * migrations — no schema to apply — skips it entirely rather than paying for a
 * PGLite instance it never queries.
 */
function pgliteBootstrapPlugin(): Plugin {
  return {
    name: "app-builder:pglite-bootstrap",
    apply: "serve",
    async configureServer(server) {
      if (!hasGlobbedMigrations(server.config.root)) return;
      try {
        const mod = (await server.ssrLoadModule("/src/lib/db.ts")) as {
          ensureDbReady?: () => Promise<void>;
        };
        if (typeof mod.ensureDbReady === "function") {
          await mod.ensureDbReady();
        }
      } catch (err) {
        console.error("[app-builder] DB bootstrap failed:", err);
        throw err;
      }
    },
  };
}

// `0.0.0.0:8080` is the live-preview contract — don't change host/port.
// The dev server starts once `src/router.tsx` and `src/routes/` exist — see
// AGENTS.md § "First scaffold".
export default defineConfig(({ command, isPreview, mode }) => {
  // Flutter reads the workspace .env. Reuse only the public Supabase values
  // in the browser build so mobile and web authenticate against the same
  // project without ever exposing the service-role key.
  // On Netlify (or any CI), VITE_* set in the dashboard take precedence.
  const workspaceEnv = loadEnv(mode, "../mobile", "");
  const publicSupabase = {
    url: process.env.VITE_SUPABASE_URL ?? workspaceEnv.SUPABASE_URL ?? "",
    anonKey: process.env.VITE_SUPABASE_ANON_KEY ?? workspaceEnv.SUPABASE_ANON_KEY ?? "",
  };
  // Netlify deploys with NITRO_PRESET=netlify (see netlify.toml at repo root).
  // Default stays "vercel" so existing previews keep working.
  const nitroPreset = (process.env.NITRO_PRESET ?? "vercel") as "vercel" | "netlify";

  return {
  server: {
    host: "0.0.0.0",
    port: 3000,
    strictPort: false,
  },
  preview: {
    host: "127.0.0.1",
    port: 3001,
    strictPort: false,
  },
  resolve: { tsconfigPaths: true },
  define: {
    "import.meta.env.VITE_SUPABASE_URL": JSON.stringify(publicSupabase.url),
    "import.meta.env.VITE_SUPABASE_ANON_KEY": JSON.stringify(publicSupabase.anonKey),
  },
  plugins: [
    pgliteBootstrapPlugin(),
    // Dev-only /__app-env, read by scripts/check-auth-invariant.mjs.
    appEnvPlugin(),
    // Build/preview-gated (never dev: nitro would open a second port). Emits
    // the Vercel server function + deep-route fallback — /auth/callback and
    // every other route must answer 200 in production — and mounts the
    // server/ middleware (install page, og injection).
    ...(command === "build" || isPreview
      ? [nitro({ preset: nitroPreset, serverDir: "./server" })]
      : []),
    tailwindcss(),
    viteReact(),
  ],
  };
});
