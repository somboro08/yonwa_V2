import { createFileRoute, Link } from "@tanstack/react-router";
import { useEffect, useState } from "react";
import {
  Compass01Icon,
  Download01Icon,
  FavouriteIcon,
  Logout01Icon,
  Moon02Icon,
  Sun01Icon,
  UserIcon,
} from "@/lib/hi";
import { Hi } from "@/lib/icons";
import { useYonwa, type YonwaState } from "@/lib/yonwa/store";
import { Button } from "@/components/ui/button";
import { getSupabase, isSupabaseConfigured, signOutSupabase } from "@/lib/yonwa/supabase";
import { ArtisanMediaManager } from "@/components/artisan-media-manager";
import { ArtisanBalancePanel } from "@/components/artisan-balance-panel";

export const Route = createFileRoute("/profile")({ component: Profile });

function Profile() {
  const user = useYonwa((s: YonwaState) => s.user);
  const setAuth = useYonwa((s: YonwaState) => s.setAuthOpen);
  const signOut = useYonwa((s: YonwaState) => s.signOut);
  const theme = useYonwa((s: YonwaState) => s.theme);
  const toggleTheme = useYonwa((s: YonwaState) => s.toggleTheme);
  const favs = useYonwa((s: YonwaState) => s.favorites);
  const bookings = useYonwa((s: YonwaState) => s.bookings);
  const [artisanTab, setArtisanTab] = useState<"profile" | "balance">("profile");
  const [applicationStatus, setApplicationStatus] = useState<string | null>(null);

  useEffect(() => {
    if (!user || user.isArtisan) return;
    const sb = getSupabase();
    if (!sb) return;
    void sb.from("artisan_applications").select("status").eq("user_id", user.id).maybeSingle()
      .then(({ data }) => setApplicationStatus(data?.status ?? null));
  }, [user]);

  if (!user) {
    return (
      <div className="mx-auto flex max-w-sm flex-col items-center px-6 py-20 text-center">
        <span className="inline-flex size-14 items-center justify-center rounded-full bg-raised text-muted">
          <Hi icon={UserIcon} size={24} />
        </span>
        <h1 className="mt-4 font-display text-2xl font-medium">
          Connecte-toi
        </h1>
        <p className="mt-2 text-sm text-muted">
          Profil, favoris, tickets — le même compte que sur mobile, dès que
          Supabase est branché.
        </p>
        <Button className="mt-6" onClick={() => setAuth(true)}>
          Se connecter
        </Button>
      </div>
    );
  }

  return (
    <div className="mx-auto max-w-[1200px] px-4 pt-4 pb-12 md:px-8">
      {user.isArtisan ? <div className="mx-auto mb-4 grid max-w-lg grid-cols-2 rounded-2xl bg-raised p-1 lg:mx-0 lg:max-w-none">
        <button type="button" onClick={() => setArtisanTab("profile")} className={`rounded-xl px-4 py-2.5 text-sm font-medium ${artisanTab === "profile" ? "bg-surface shadow-[var(--shadow-border)]" : "text-muted"}`}>Profil</button>
        <button type="button" onClick={() => setArtisanTab("balance")} className={`rounded-xl px-4 py-2.5 text-sm font-medium ${artisanTab === "balance" ? "bg-surface shadow-[var(--shadow-border)]" : "text-muted"}`}>Solde</button>
      </div> : null}
      {user.isArtisan && artisanTab === "balance" ? <div className="mx-auto max-w-2xl"><ArtisanBalancePanel userId={user.id} /></div> :
      <div className="lg:grid lg:grid-cols-[360px_minmax(0,1fr)] lg:gap-10">
        {/* Colonne gauche façon Luma : identité sticky */}
        <aside className="min-w-0 self-start lg:sticky lg:top-32 lg:space-y-4">
          <div className="rounded-2xl bg-surface p-5 shadow-[var(--shadow-border)]">
            <div className="flex items-center gap-4">
              <span className="inline-flex size-16 shrink-0 items-center justify-center overflow-hidden rounded-2xl bg-primary text-xl font-semibold text-primary-fg">
                {user.avatarUrl ? <img src={user.avatarUrl} alt="Avatar" className="size-full object-cover" /> : user.displayName.slice(0, 1).toUpperCase()}
              </span>
              <div className="min-w-0">
                <h1 className="truncate font-display text-2xl font-medium">{user.displayName}</h1>
                <p className="truncate text-sm text-muted">{user.email}</p>
              </div>
            </div>
            <div className="mt-5 grid grid-cols-2 gap-3">
              <Stat n={favs.length} l="Favoris" />
              <Stat n={bookings.length} l="Réservations" />
            </div>
            <div className="mt-4 grid grid-cols-2 gap-2">
              <Link
                to="/edit-profile"
                className="rounded-xl bg-raised px-3 py-2.5 text-center text-sm font-medium"
              >
                Modifier
              </Link>
              <button
                type="button"
                onClick={toggleTheme}
                className="rounded-xl bg-raised px-3 py-2.5 text-sm font-medium"
              >
                {theme === "dark" ? "Mode clair" : "Mode sombre"}
              </button>
            </div>
            <button
              type="button"
              onClick={() => { void signOutSupabase(); signOut(); }}
              className="mt-2 flex w-full items-center justify-center gap-2 rounded-xl px-3 py-2.5 text-sm font-medium text-muted"
            >
              <Hi icon={Logout01Icon} size={16} />
              Se déconnecter
            </button>
          </div>
          <p className="hidden text-center text-xs text-faint lg:block">
            {isSupabaseConfigured()
              ? "Connecté au backend Supabase Yonwa."
              : "Mode vitrine — les données vivent ici, Supabase se branche avec tes clés publiques."}
          </p>
        </aside>

        {/* Colonne droite : actions en grille 2 colonnes sur desktop */}
        <div className="min-w-0 pt-2">
      <div className="mt-8 space-y-2 lg:mt-0">
        <div className="lg:grid lg:grid-cols-2 lg:gap-3 lg:space-y-0 lg:[&>*]:m-0 space-y-2">
        <Link
          to="/edit-profile"
          className="flex items-center gap-3 rounded-2xl bg-surface px-4 py-3.5 shadow-[var(--shadow-border)] lg:hidden"
        >
          <span className="inline-flex size-10 items-center justify-center rounded-full bg-raised">✎</span>
          <span className="text-sm font-medium">Modifier mon profil</span>
        </Link>
        <Link
          to="/journal"
          className="flex items-center gap-3 rounded-2xl bg-surface px-4 py-3.5 shadow-[var(--shadow-border)]"
        >
          <span className="inline-flex size-10 items-center justify-center rounded-full bg-primary/10 text-primary">
            <Hi icon={Compass01Icon} size={18} />
          </span>
          <div className="min-w-0 flex-1">
            <span className="block text-sm font-medium">Carnet de voyage</span>
            <span className="block text-xs text-muted">Badges, statistiques & timeline</span>
          </div>
        </Link>

        <Link
          to="/scratch-card"
          className="flex items-center gap-3 rounded-2xl bg-surface px-4 py-3.5 shadow-[var(--shadow-border)]"
        >
          <span className="inline-flex size-10 items-center justify-center rounded-full bg-primary/10 text-primary">
            🎁
          </span>
          <div className="min-w-0 flex-1">
            <span className="block text-sm font-medium">Carte à gratter surprise</span>
            <span className="block text-xs text-muted">Grattez pour débloquer votre cadeau</span>
          </div>
        </Link>

        {user.isArtisan ? <Link to="/publish" className="flex items-center gap-3 rounded-2xl bg-surface px-4 py-3.5 shadow-[var(--shadow-border)]"><span className="inline-flex size-10 items-center justify-center rounded-full bg-raised">✍️</span><div className="min-w-0 flex-1"><span className="block text-sm font-medium">Publier une expérience</span><span className="block text-xs text-muted">Proposer un nouvel atelier ou une visite</span></div></Link> : <Link to="/artisan-application" className="flex items-center gap-3 rounded-2xl border border-primary/20 bg-primary/5 px-4 py-3.5"><span className="inline-flex size-10 items-center justify-center rounded-full bg-primary/10 text-primary">✦</span><div className="min-w-0 flex-1"><span className="block text-sm font-medium">{applicationStatus === "draft" ? "Continuer ma candidature artisan" : applicationStatus ? "Suivre ma candidature artisan" : "Devenir artisan sur Yonwa"}</span><span className="block text-xs text-muted">{applicationStatus === "pending_review" ? "Dossier transmis · consulter le statut" : "Présenter ton activité à l’équipe Yonwa"}</span></div><span aria-hidden>→</span></Link>}

        <Link
          to="/favorites"
          className="flex items-center gap-3 rounded-2xl bg-surface px-4 py-3.5 shadow-[var(--shadow-border)]"
        >
          <span className="inline-flex size-10 items-center justify-center rounded-full bg-raised">
            <Hi icon={FavouriteIcon} size={18} />
          </span>
          <span className="text-sm font-medium">Mes favoris</span>
        </Link>
        <Link
          to="/conversations"
          className="flex items-center gap-3 rounded-2xl bg-surface px-4 py-3.5 shadow-[var(--shadow-border)]"
        >
          <span className="inline-flex size-10 items-center justify-center rounded-full bg-raised">💬</span>
          <span className="text-sm font-medium">Mes messages</span>
        </Link>
        <Link
          to="/installer"
          className="flex items-center gap-3 rounded-2xl bg-surface px-4 py-3.5 shadow-[var(--shadow-border)]"
        >
          <span className="inline-flex size-10 items-center justify-center rounded-full bg-raised">
            <Hi icon={Download01Icon} size={18} />
          </span>
          <div className="min-w-0 flex-1">
            <span className="block text-sm font-medium">Installer l'application</span>
            <span className="block text-xs text-muted">Yonwa sur votre écran d'accueil</span>
          </div>
        </Link>
        {user.isArtisan ? (
          <>
            <Link to="/artisan/$id/experiences" params={{ id: user.id }} className="flex items-center gap-3 rounded-2xl bg-surface px-4 py-3.5 shadow-[var(--shadow-border)]">
              <span className="inline-flex size-10 items-center justify-center rounded-full bg-primary/10 text-primary">◈</span>
              <span className="text-sm font-medium">Mes expériences</span>
            </Link>
            <Link to="/artisan/$id/calendar" params={{ id: user.id }} className="flex items-center gap-3 rounded-2xl bg-surface px-4 py-3.5 shadow-[var(--shadow-border)]">
              <span className="inline-flex size-10 items-center justify-center rounded-full bg-primary/10 text-primary">⌁</span>
              <span className="text-sm font-medium">Mon agenda</span>
            </Link>
            <Link to="/ticket-validation" className="flex items-center gap-3 rounded-2xl bg-surface px-4 py-3.5 shadow-[var(--shadow-border)]">
              <span className="inline-flex size-10 items-center justify-center rounded-full bg-primary/10 text-primary">▣</span>
              <span className="text-sm font-medium">Valider un ticket</span>
            </Link>
            <div className="mt-4">
              <ArtisanMediaManager artisanId={user.id} artisanName={user.displayName} />
            </div>
          </>
        ) : null}
        {user.isAdmin ? (
          <Link to="/admin/events" className="flex items-center gap-3 rounded-2xl bg-surface px-4 py-3.5 shadow-[var(--shadow-border)]">
            <span className="inline-flex size-10 items-center justify-center rounded-full bg-primary/10 text-primary">▦</span>
            <span className="text-sm font-medium">Gérer les événements</span>
          </Link>
        ) : null}

        <div className="lg:hidden">
          <Row
            icon={theme === "dark" ? Sun01Icon : Moon02Icon}
            label={theme === "dark" ? "Passer en mode clair" : "Passer en mode sombre"}
            onClick={toggleTheme}
          />
          <Row icon={Logout01Icon} label="Se déconnecter" onClick={() => { void signOutSupabase(); signOut(); }} />
        </div>
        </div>

      <p className="mt-10 text-center text-xs text-faint lg:hidden">
        {isSupabaseConfigured()
          ? "Connecté au backend Supabase Yonwa."
          : "Mode vitrine — les données vivent ici, Supabase se branche avec tes clés publiques."}
      </p>
        </div>
        </div>
      </div>}
    </div>
  );
}

function Stat({ n, l }: { n: number; l: string }) {
  return (
    <div className="rounded-2xl bg-surface p-4 shadow-[var(--shadow-border)]">
      <p className="font-display text-3xl font-medium tabular-nums">{n}</p>
      <p className="mt-1 text-xs text-muted">{l}</p>
    </div>
  );
}

function Row({
  icon,
  label,
  onClick,
}: {
  icon: Parameters<typeof Hi>[0]["icon"];
  label: string;
  onClick: () => void;
}) {
  return (
    <button
      type="button"
      onClick={onClick}
      className="flex w-full items-center gap-3 rounded-2xl bg-surface px-4 py-3.5 text-left shadow-[var(--shadow-border)]"
    >
      <span className="inline-flex size-10 items-center justify-center rounded-full bg-raised">
        <Hi icon={icon} size={18} />
      </span>
      <span className="text-sm font-medium">{label}</span>
    </button>
  );
}
