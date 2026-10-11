import { useEffect, useState } from "react";
import { createFileRoute, useNavigate } from "@tanstack/react-router";
import { getSupabaseSession, sanitizeYonwaOrigin } from "@/lib/yonwa/supabase";

export const Route = createFileRoute("/auth/callback")({ component: AuthCallback });

/** Nom de fenêtre posé par `handleGoogle` : marqueur d'un retour en popup. */
const POPUP_NAME = "yonwa-google-auth";

type FallbackState = "close-blocked" | "failed" | null;

function AuthCallback() {
  const navigate = useNavigate();
  const [fallback, setFallback] = useState<FallbackState>(null);

  useEffect(() => {
    const params = new URLSearchParams(window.location.search);
    const dest = sanitizeYonwaOrigin(params.get("yonwa_origin"));
    const hash = window.location.hash;
    const errorInHash =
      /[#&]error=/.test(hash) || /[?&]error=/.test(window.location.search);
    const isPopup = window.name === POPUP_NAME;

    // Pont IP locale : livrer les jetons sur l'origine de l'app d'un coup.
    // On reprend search + hash (les flux PKCE arrivent en ?code=) pour que la
    // seconde passe soit identique. Google coupe window.opener (COOP) pendant
    // la sélection du compte, donc ni postMessage ni close cross-fenêtre ne
    // peuvent partir d'ici ; en atterrissant sur l'origine d'origine avec les
    // jetons, la session y est écrite dans un stockage partagé avec la fenêtre
    // mère, qui attend en polling (et reçoit l'événement storage).
    if (!errorInHash && dest && dest !== window.location.origin) {
      window.location.replace(`${dest}/auth/callback${window.location.search}${hash}`);
      return;
    }

    let active = true;
    const timers: number[] = [];
    const later = (fn: () => void, ms: number) => {
      timers.push(window.setTimeout(fn, ms));
    };

    const closeSelf = () => {
      try {
        window.close();
      } catch {
        /* le navigateur refuse pour l'instant : on retentera */
      }
    };

    const finishWithSession = () => {
      if (!isPopup) {
        // Visite directe (lien de confirmation email, onglet principal) :
        // un onglet ne peut pas se refermer, on y fait la redirection.
        void navigate({ to: "/" });
        return;
      }
      // La fenêtre mère sonde le même stockage : elle ferme le layer et
      // affiche le toast. Ici on ne fait que refermer la fenêtre (seul un
      // close d'une fenêtre sur elle-même passe le COOP). Certains navigateurs
      // refusent le premier appel pendant le chargement : on retente, puis on
      // propose un bouton si le refus persiste — on ne recharge JAMAIS l'app
      // dans la fenêtre de connexion.
      closeSelf();
      later(closeSelf, 250);
      later(closeSelf, 900);
      later(() => {
        if (active) setFallback("close-blocked");
      }, 1500);
    };

    // getSession peut résoudre avant que supabase-js ait traité les jetons de
    // l'URL : on retente quelques fois avant de conclure à un échec.
    const attempt = (triesLeft: number) => {
      void getSupabaseSession()
        .then((session) => {
          if (!active) return;
          if (session) {
            finishWithSession();
            return;
          }
          if (triesLeft > 0) {
            later(() => attempt(triesLeft - 1), 250);
          } else if (isPopup) {
            setFallback("failed");
          } else {
            void navigate({ to: "/" });
          }
        })
        .catch(() => {
          if (!active) return;
          if (triesLeft > 0) {
            later(() => attempt(triesLeft - 1), 250);
          } else if (isPopup) {
            setFallback("failed");
          } else {
            void navigate({ to: "/" });
          }
        });
    };
    attempt(errorInHash ? 0 : 14);

    return () => {
      active = false;
      for (const timer of timers) window.clearTimeout(timer);
    };
  }, [navigate]);

  if (fallback === "close-blocked") {
    return (
      <div className="flex min-h-dvh items-center justify-center bg-bg px-6 text-center">
        <div>
          <p className="font-display text-2xl">Connecté !</p>
          <p className="mt-2 text-sm text-muted">
            Ta session est enregistrée sur Yonwa. Ferme cette fenêtre pour
            retrouver l'application.
          </p>
          <button
            type="button"
            onClick={() => window.close()}
            className="mt-5 inline-flex h-11 items-center rounded-full bg-primary px-6 text-sm font-semibold text-primary-fg"
          >
            Fermer cette fenêtre
          </button>
        </div>
      </div>
    );
  }

  if (fallback === "failed") {
    return (
      <div className="flex min-h-dvh items-center justify-center bg-bg px-6 text-center">
        <div>
          <p className="font-display text-2xl">Connexion non aboutie</p>
          <p className="mt-2 text-sm text-muted">
            Ferme cette fenêtre et relance « Continuer avec Google » depuis
            Yonwa.
          </p>
          <button
            type="button"
            onClick={() => window.close()}
            className="mt-5 inline-flex h-11 items-center rounded-full bg-primary px-6 text-sm font-semibold text-primary-fg"
          >
            Fermer cette fenêtre
          </button>
        </div>
      </div>
    );
  }

  return (
    <div className="flex min-h-dvh items-center justify-center bg-bg px-6 text-center">
      <div>
        <p className="font-display text-2xl">Connexion Google</p>
        <p className="mt-2 text-sm text-muted">
          Finalisation de ta connexion Yonwa...
        </p>
      </div>
    </div>
  );
}
