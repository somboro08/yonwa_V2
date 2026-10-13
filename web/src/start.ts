import { createMiddleware, createStart } from "@tanstack/react-start";

const legacyInstallRedirect = createMiddleware().server(
  async ({ next, request }) => {
    const url = new URL(request.url);
    if (url.searchParams.get("install") === "1") {
      return Response.redirect(new URL("/installer", url), 302);
    }
    return next();
  },
);

export const startInstance = createStart(() => ({
  requestMiddleware: [legacyInstallRedirect],
}));
