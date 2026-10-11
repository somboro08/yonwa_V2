import { createFileRoute, Link } from "@tanstack/react-router";
import { useYonwa, type YonwaState } from "@/lib/yonwa/store";
import { ExperienceCard } from "@/components/experience-card";
import { ArtisanMediaManager } from "@/components/artisan-media-manager";
import { ArtisanMediaSection } from "@/components/artisan-media-section";

export const Route = createFileRoute("/artisan/$id")({ component: Artisan });

function Artisan() {
  const { id } = Route.useParams();
  const user = useYonwa((s: YonwaState) => s.user);
  const experiences = useYonwa((s: YonwaState) => s.experiences);
  const list = experiences.filter((experience) => experience.guideId === id);
  const guide = list[0] ?? experiences.find((e) => e.guideId === id);
  // Publishing is only possible on your own profile: the storage folder and
  // the RLS policy both key on the signed-in user id.
  const isOwnProfile = Boolean(user && user.id === id);

  if (!guide) {
    return (
      <div className="px-6 py-16 text-center">
        <p>Artisan introuvable</p>
        <Link to="/explore" className="mt-3 inline-block text-sm text-primary">
          Explorer
        </Link>
      </div>
    );
  }

  return (
    <div className="px-4 pt-8 md:px-8 space-y-8">
      <div>
        <div className="flex items-center gap-4">
          <span className="inline-flex size-16 items-center justify-center rounded-full bg-primary text-xl font-semibold text-primary-fg">
            {guide.guideName.slice(0, 1)}
          </span>
          <div>
            <p className="text-[11px] font-medium tracking-[0.16em] text-muted uppercase">
              Artisan / Guide Certifié
            </p>
            <h1 className="font-display text-3xl font-medium">{guide.guideName}</h1>
          </div>
        </div>
        <p className="mt-4 max-w-xl text-[15px] leading-relaxed text-muted">
          {guide.guideBio}
        </p>
        <div className="mt-5 flex flex-wrap gap-2">
          <Link to="/artisan/$id/experiences" params={{ id }} className="rounded-full bg-fg px-4 py-2 text-sm text-bg">Toutes les expériences</Link>
          <Link to="/artisan/$id/calendar" params={{ id }} className="rounded-full bg-raised px-4 py-2 text-sm">Voir les disponibilités</Link>
        </div>
      </div>

      {/* Contenu Média (Format 9:16) */}
      <ArtisanMediaSection artisanId={id} artisanName={guide.guideName} />

      {/* Espace de Gestion CRUD Contenus Médias — réservé à son propre profil */}
      {isOwnProfile ? (
        <ArtisanMediaManager artisanId={id} artisanName={guide.guideName} />
      ) : (
        <div className="rounded-3xl bg-surface p-5 text-center text-xs text-muted shadow-[var(--shadow-border)]">
          La publication de vidéos et de séries photos se fait depuis votre profil.
        </div>
      )}

      <div>
        <h2 className="font-display text-xl font-medium">Expériences de {guide.guideName}</h2>
        <div className="mt-4 grid gap-4 sm:grid-cols-2">
          {list.map((e) => (
            <ExperienceCard key={e.id} experience={e} />
          ))}
        </div>
      </div>
    </div>
  );
}
