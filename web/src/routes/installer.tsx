import { useMemo } from "react";
import { createFileRoute, Link } from "@tanstack/react-router";
import { ArrowLeft01Icon, Download01Icon, Home01Icon, Share01Icon, SmartphoneIcon } from "@/lib/hi";
import { Hi } from "@/lib/icons";
import { cn } from "@/lib/utils";

export const Route = createFileRoute("/installer")({ component: InstallerPage });

type Platform = "ios" | "android" | "desktop";

function detectPlatform(): Platform {
  if (typeof navigator === "undefined") return "desktop";
  const ua = navigator.userAgent.toLowerCase();
  if (/iphone|ipad|ipod/.test(ua)) return "ios";
  if (/android/.test(ua)) return "android";
  return "desktop";
}

function Step({ n, children }: { n: number; children: React.ReactNode }) {
  return (
    <li className="flex items-start gap-3">
      <span className="flex size-7 shrink-0 items-center justify-center rounded-full bg-[#f3c565] text-sm font-bold text-navy">
        {n}
      </span>
      <p className="pt-1 text-sm leading-relaxed">{children}</p>
    </li>
  );
}

function InstallerPage() {
  const platform = useMemo(detectPlatform, []);
  const card = (id: Platform, title: string, active: boolean, body: React.ReactNode) => (
    <div
      className={cn(
        "rounded-[28px] bg-surface p-6 shadow-[var(--shadow-border)]",
        active && "ring-2 ring-[#f3c565]",
      )}
    >
      <div className="flex items-center justify-between">
        <h2 className="font-display text-xl">{title}</h2>
        {active ? (
          <span className="rounded-full bg-[#f3c565] px-3 py-1 text-[11px] font-bold text-navy uppercase">
            Votre appareil
          </span>
        ) : null}
      </div>
      <ol className="mt-4 space-y-3">{body}</ol>
    </div>
  );

  return (
    <div className="px-4 pt-6 pb-10 md:px-8">
      <div className="mx-auto max-w-lg">
        <Link to="/" className="inline-flex items-center gap-2 text-sm text-muted">
          <Hi icon={ArrowLeft01Icon} size={16} />
          Accueil
        </Link>

        <div className="mt-6 flex items-center gap-4">
          <img
            src="/icons/icon-192.png"
            alt="Icône Yonwa"
            width={72}
            height={72}
            className="size-[72px] rounded-[20px] shadow-md"
          />
          <div>
            <h1 className="font-display text-3xl">Installer Yonwa</h1>
            <p className="mt-1 text-sm text-muted">
              Ajoutez Yonwa à votre écran d'accueil et utilisez-le comme une application.
            </p>
          </div>
        </div>

        <div className="mt-6 space-y-4">
          {card(
            "ios",
            "iPhone / iPad (Safari)",
            platform === "ios",
            <>
              <Step n={1}>
                Ouvrez Yonwa dans <strong>Safari</strong> — pas depuis WhatsApp, Messenger ou un
                autre navigateur intégré.
              </Step>
              <Step n={2}>
                Touchez le bouton{" "}
                <strong>
                  Partager <Hi icon={Share01Icon} size={14} className="inline" />
                </strong>{" "}
                en bas de l'écran.
              </Step>
              <Step n={3}>
                Faites défiler puis choisissez <strong>« Sur l'écran d'accueil »</strong>, et
                touchez <strong>Ajouter</strong>.
              </Step>
            </>,
          )}

          {card(
            "android",
            "Android (Chrome)",
            platform === "android",
            <>
              <Step n={1}>
                Ouvrez Yonwa dans <strong>Chrome</strong>.
              </Step>
              <Step n={2}>
                Ouvrez le menu <strong>⋮</strong> en haut à droite.
              </Step>
              <Step n={3}>
                Choisissez <strong>« Ajouter à l'écran d'accueil »</strong> ou{" "}
                <strong>« Installer l'application »</strong>, puis confirmez.
              </Step>
            </>,
          )}

          {platform === "desktop"
            ? card(
                "desktop",
                "Ordinateur",
                true,
                <>
                  <Step n={1}>
                    Cliquez sur l'icône{" "}
                    <strong>
                      <Hi icon={Download01Icon} size={14} className="inline" /> Installer
                    </strong>{" "}
                    dans la barre d'adresse de Chrome ou Edge.
                  </Step>
                  <Step n={2}>
                    Confirmez l'installation : Yonwa s'ouvre ensuite dans sa propre fenêtre.
                  </Step>
                </>,
              )
            : null}
        </div>

        <div className="mt-4 rounded-[28px] bg-surface p-6 shadow-[var(--shadow-border)]">
          <div className="flex items-center gap-3">
            <span className="inline-flex size-12 items-center justify-center rounded-full bg-primary/10 text-primary">
              <Hi icon={SmartphoneIcon} size={22} />
            </span>
            <h2 className="font-display text-xl">Pourquoi l'installer ?</h2>
          </div>
          <ul className="mt-4 space-y-2 text-sm text-muted">
            <li className="flex items-center gap-2">
              <Hi icon={Home01Icon} size={16} className="text-primary" />
              Lancement en un toucher depuis l'écran d'accueil, en plein écran.
            </li>
            <li className="flex items-center gap-2">
              <Hi icon={Download01Icon} size={16} className="text-primary" />
              L'accueil reste consultable même sans connexion.
            </li>
            <li className="flex items-center gap-2">
              <Hi icon={Share01Icon} size={16} className="text-primary" />
              Mises à jour automatiques, rien à télécharger sur un store.
            </li>
          </ul>
        </div>
      </div>
    </div>
  );
}
