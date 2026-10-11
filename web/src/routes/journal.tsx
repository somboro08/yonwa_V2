import { createFileRoute, Link } from "@tanstack/react-router";
import { Compass01Icon, FavouriteIcon, StarIcon, TicketsIcon } from "@/lib/hi";
import { Hi } from "@/lib/icons";
import { useYonwa, type YonwaState } from "@/lib/yonwa/store";
import type { Booking } from "@/lib/yonwa/types";
import { formatDate } from "@/lib/yonwa/format";
import { Button } from "@/components/ui/button";

export const Route = createFileRoute("/journal")({ component: Journal });

const BADGES = [
  { id: "b1", title: "Explorateur", desc: "Première immersion réservée sur Yonwa", icon: Compass01Icon, req: 1 },
  { id: "b2", title: "Globe-trotter", desc: "3 immersions culturelles accomplies", icon: StarIcon, req: 3 },
  { id: "b3", title: "Ambassadeur", desc: "5 immersions guidées au Bénin", icon: TicketsIcon, req: 5 },
  { id: "b4", title: "Cœur d'artisan", desc: "Avis laissé sur une expérience", icon: FavouriteIcon, req: 1 },
];

function Journal() {
  const user = useYonwa((s: YonwaState) => s.user);
  const setAuth = useYonwa((s: YonwaState) => s.setAuthOpen);
  const bookings = useYonwa((s: YonwaState) => s.bookings);

  if (!user) {
    return (
      <div className="mx-auto max-w-sm px-6 py-20 text-center">
        <span className="inline-flex size-14 items-center justify-center rounded-full bg-raised text-muted">
          <Hi icon={Compass01Icon} size={24} />
        </span>
        <h1 className="mt-4 font-display text-2xl font-medium">Carnet de voyage</h1>
        <p className="mt-2 text-sm text-muted">Connecte-toi pour suivre tes badges, tes étapes et ta timeline.</p>
        <Button className="mt-6" onClick={() => setAuth(true)}>
          Se connecter
        </Button>
      </div>
    );
  }

  const completed = bookings.filter((b: Booking) => b.status === "confirmée");
  const cities = Array.from(new Set(bookings.map((b: Booking) => b.experienceTitle)));

  return (
    <div className="px-4 pt-5 md:px-8 md:pt-8">
      <div className="flex flex-col gap-1 md:flex-row md:items-center md:justify-between">
        <div>
          <h1 className="font-display text-3xl font-medium md:text-4xl">Carnet de voyage</h1>
          <p className="mt-1 text-sm text-muted">Ton parcours d’immersion et tes souvenirs du Bénin.</p>
        </div>
        <Link to="/scratch-card" className="mt-3 inline-flex h-11 items-center gap-2 rounded-full bg-primary px-5 text-sm font-medium text-primary-fg shadow-md md:mt-0">
          🎁 Carte Surprise
        </Link>
      </div>

      <div className="mt-6 grid gap-4 sm:grid-cols-3">
        <div className="rounded-[24px] bg-surface p-5 shadow-[var(--shadow-border)]">
          <p className="font-display text-3xl font-medium tabular-nums">{bookings.length}</p>
          <p className="mt-1 text-xs text-muted">Expériences réservées</p>
        </div>
        <div className="rounded-[24px] bg-surface p-5 shadow-[var(--shadow-border)]">
          <p className="font-display text-3xl font-medium tabular-nums">{completed.length}</p>
          <p className="mt-1 text-xs text-muted">Immersions confirmées</p>
        </div>
        <div className="rounded-[24px] bg-surface p-5 shadow-[var(--shadow-border)]">
          <p className="font-display text-3xl font-medium tabular-nums">{cities.length}</p>
          <p className="mt-1 text-xs text-muted">Pépites explorées</p>
        </div>
      </div>

      <section className="mt-10">
        <h2 className="font-display text-2xl font-medium">Badges culturels</h2>
        <div className="mt-4 grid gap-3 sm:grid-cols-2 lg:grid-cols-4">
          {BADGES.map((b) => {
            const unlocked = bookings.length >= b.req;
            return (
              <div key={b.id} className={`rounded-[24px] p-4 border ${unlocked ? "border-primary/40 bg-surface shadow-[var(--shadow-border)]" : "border-border bg-raised opacity-60"}`}>
                <div className={`inline-flex size-11 items-center justify-center rounded-full ${unlocked ? "bg-primary text-primary-fg" : "bg-border text-muted"}`}>
                  <Hi icon={b.icon} size={20} />
                </div>
                <h3 className="mt-3 text-base font-medium">{b.title}</h3>
                <p className="mt-1 text-xs text-muted">{b.desc}</p>
                <span className="mt-3 inline-block rounded-full bg-raised px-2.5 py-0.5 text-[11px] font-medium text-muted">
                  {unlocked ? "Débloqué ✨" : `Requis : ${b.req}`}
                </span>
              </div>
            );
          })}
        </div>
      </section>

      <section className="mt-10">
        <h2 className="font-display text-2xl font-medium">Timeline de tes aventures</h2>
        {bookings.length === 0 ? (
          <div className="mt-6 rounded-[24px] bg-surface p-8 text-center shadow-[var(--shadow-border)]">
            <p className="text-sm text-muted">Pas encore d'immersion inscrite dans ton carnet.</p>
            <Link to="/explore" className="mt-4 inline-block text-sm font-medium text-primary">
              Explorer le catalogue
            </Link>
          </div>
        ) : (
          <div className="mt-6 space-y-4">
            {bookings.map((b: Booking, i: number) => (
              <div key={b.id} className="relative flex gap-4 pl-2">
                <div className="flex flex-col items-center">
                  <div className="size-3.5 rounded-full bg-primary" />
                  {i < bookings.length - 1 ? <div className="w-0.5 flex-1 bg-border" /> : null}
                </div>
                <div className="flex-1 pb-6">
                  <div className="rounded-[20px] bg-surface p-4 shadow-[var(--shadow-border)]">
                    <span className="text-xs font-medium text-primary uppercase">{formatDate(b.date)}</span>
                    <h3 className="mt-1 text-base font-medium">{b.experienceTitle}</h3>
                    <p className="mt-0.5 text-xs text-muted">{b.participants} participant(s) · {b.slot}</p>
                  </div>
                </div>
              </div>
            ))}
          </div>
        )}
      </section>
    </div>
  );
}
