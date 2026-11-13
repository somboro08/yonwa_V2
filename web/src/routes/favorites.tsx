import { createFileRoute, Link } from "@tanstack/react-router";
import { FavouriteIcon } from "@/lib/hi";
import { Hi } from "@/lib/icons";
import { useYonwa, type YonwaState } from "@/lib/yonwa/store";
import { ExperienceCard } from "@/components/experience-card";
import { ExperienceCardSkeleton } from "@/components/skeleton";

export const Route = createFileRoute("/favorites")({ component: Favorites });

function Favorites() {
  const ids = useYonwa((s: YonwaState) => s.favorites);
  const experiences = useYonwa((s: YonwaState) => s.experiences);
  const accountLoading = useYonwa((s: YonwaState) => s.accountLoading);
  const list = experiences.filter((e) => ids.includes(e.id));

  return (
    <div className="px-4 pt-5 md:px-8 md:pt-8">
      <h1 className="font-display text-3xl font-medium">Favoris</h1>
      {accountLoading ? (
        <div className="mt-5 grid gap-4 sm:grid-cols-2">
          {Array.from({ length: 4 }).map((_, i) => (
            <ExperienceCardSkeleton key={i} />
          ))}
        </div>
      ) : list.length === 0 ? (
        <div className="mt-16 flex flex-col items-center text-center">
          <span className="inline-flex size-14 items-center justify-center rounded-full bg-raised text-muted">
            <Hi icon={FavouriteIcon} size={22} />
          </span>
          <p className="mt-4 text-sm text-muted">
            Rien encore. Touche le cœur sur une carte.
          </p>
          <Link to="/explore" className="mt-4 text-sm font-medium text-primary">
            Explorer
          </Link>
        </div>
      ) : (
        <div className="mt-5 grid gap-4 sm:grid-cols-2">
          {list.map((e) => (
            <ExperienceCard key={e.id} experience={e} />
          ))}
        </div>
      )}
    </div>
  );
}
