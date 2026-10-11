#!/usr/bin/env node
/**
 * Regenerate `src/routeTree.gen.ts`.
 *
 * The workspace's Vite config does not register `@tanstack/router-plugin`, so
 * adding a file under `src/routes/` never updated the route tree: `/series`
 * existed on disk but was missing from the router (and from `tsc`). Run this
 * whenever a route is added, renamed or removed.
 */
import { Generator, getConfig } from "@tanstack/router-generator";

const root = process.cwd();

const config = getConfig(
  {
    target: "react",
    routesDirectory: "./src/routes",
    generatedRouteTree: "./src/routeTree.gen.ts",
    quoteStyle: "single",
    semicolons: false,
  },
  root,
);

const generator = new Generator({ config, root });
await generator.run();
console.log("routeTree.gen.ts regenerated");
