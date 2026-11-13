import { useEffect, useState } from "react";
import { createFileRoute, Link } from "@tanstack/react-router";
import { Calendar03Icon, TicketsIcon } from "@/lib/hi";
import { Hi } from "@/lib/icons";
import { useYonwa, type YonwaState } from "@/lib/yonwa/store";
import type { Booking, Ticket } from "@/lib/yonwa/types";
import { formatDate, formatFcfa } from "@/lib/yonwa/format";
import { Button } from "@/components/ui/button";
import { cn } from "@/lib/utils";
import { cancelBookingInDb, loadTickets } from "@/lib/yonwa/supabase";

export const Route = createFileRoute("/bookings")({ component: Bookings });

function Bookings() {
  const user = useYonwa((s: YonwaState) => s.user);
  const setAuth = useYonwa((s: YonwaState) => s.setAuthOpen);
  const bookings = useYonwa((s: YonwaState) => s.bookings);
  const cancel = useYonwa((s: YonwaState) => s.cancelBooking);
  const [tickets, setTickets] = useState<Ticket[]>([]);
  const [ticketsLoading, setTicketsLoading] = useState(false);

  useEffect(() => {
    if (!user) return;
    let alive = true;
    setTicketsLoading(true);
    void loadTickets(user.id)
      .then((items) => {
        if (alive) setTickets(items);
      })
      .finally(() => {
        if (alive) setTicketsLoading(false);
      });
    return () => {
      alive = false;
    };
  }, [user]);

  if (!user) {
    return (
      <Empty
        icon={Calendar03Icon}
        title="Tes réservations t’attendent"
        body="Connecte-toi pour voir tes tickets et ton historique."
        action="Se connecter"
        onClick={() => setAuth(true)}
      />
    );
  }

  const upcoming = bookings.filter((b: Booking) => b.status !== "annulée");
  const past = bookings.filter((b: Booking) => b.status === "annulée");

  return (
    <div className="px-4 pt-5 md:px-8 md:pt-8">
      <h1 className="font-display text-3xl font-medium">Tickets & réservations</h1>
      <p className="mt-1 text-sm text-muted">
        Tes immersions, confirmées ou à retrouver.
      </p>
      {ticketsLoading ? (
        <section className="mt-6 rounded-[24px] bg-primary/10 p-4">
          <div className="h-6 w-52 animate-pulse rounded-full bg-border" />
          <div className="mt-3 grid gap-2 sm:grid-cols-2">
            {Array.from({ length: 2 }).map((_, i) => (
              <div key={i} className="h-[70px] animate-pulse rounded-2xl bg-surface" />
            ))}
          </div>
        </section>
      ) : tickets.length ? (
        <section className="mt-6 rounded-[24px] bg-primary/10 p-4">
          <div className="flex items-center justify-between gap-3"><div><h2 className="font-display text-xl font-medium">Tes tickets disponibles</h2><p className="mt-1 text-xs text-muted">Les QR générés par le paiement sont communs au mobile et au Web.</p></div><span className="rounded-full bg-primary px-3 py-1 text-xs font-semibold text-primary-fg">{tickets.length}</span></div>
          <div className="mt-3 grid gap-2 sm:grid-cols-2">{tickets.map((ticket) => <Link key={ticket.id} to="/ticket/$id" params={{ id: ticket.bookingId }} className="flex items-center justify-between rounded-2xl bg-surface px-3 py-3 shadow-[var(--shadow-border)]"><span><span className="block text-sm font-medium">{ticket.ticketCode}</span><span className="text-xs text-muted">{ticket.ticketType} · {ticket.status}</span></span><span className="text-xs font-medium text-primary">Voir le QR</span></Link>)}</div>
        </section>
      ) : null}
      {bookings.length === 0 ? (
        <Empty
          icon={TicketsIcon}
          title="Pas encore de ticket"
          body="Explore le catalogue et réserve une première expérience."
        />
      ) : (
        <div className="mt-6 space-y-3">
          {upcoming.map((b: Booking) => (
            <article
              key={b.id}
              className="flex gap-3 rounded-[24px] bg-surface p-3 shadow-[var(--shadow-border)]"
            >
              <img
                src={b.experienceImageUrl}
                alt=""
                className="size-24 rounded-[18px] object-cover"
              />
              <div className="min-w-0 flex-1 py-1">
                <p className="truncate font-medium">{b.experienceTitle}</p>
                <p className="mt-0.5 text-sm text-muted">
                  {formatDate(b.date)} · {b.slot} · {b.participants} pers.
                </p>
                <p className="mt-1 text-sm tabular-nums">{formatFcfa(b.totalFcfa)}</p>
                <div className="mt-2 flex flex-wrap items-center gap-2">
                  <span
                    className={cn(
                      "rounded-full px-2 py-0.5 text-[11px] font-medium",
                      b.status === "confirmée"
                        ? "bg-success/15 text-success"
                        : "bg-raised text-muted",
                    )}
                  >
                    {b.status}
                  </span>
                  <Link
                    to="/booking/$id"
                    params={{ id: b.id }}
                    className="rounded-full bg-raised px-2.5 py-0.5 text-[11px] font-medium text-muted hover:bg-border"
                  >
                    Détails
                  </Link>
                  <Link
                    to="/ticket/$id"
                    params={{ id: b.id }}
                    className="rounded-full bg-primary/10 px-2.5 py-0.5 text-[11px] font-medium text-primary hover:bg-primary/20"
                  >
                    Voir Ticket QR
                  </Link>
                  {b.status === "confirmée" ? (
                    <button
                      type="button"
                      className="text-[11px] text-muted hover:underline"
                      onClick={async () => {
                        if (await cancelBookingInDb(b.id)) cancel(b.id);
                      }}
                    >
                      Annuler
                    </button>
                  ) : null}
                </div>
              </div>
            </article>
          ))}
          {past.length ? (
            <p className="pt-4 text-xs tracking-wide text-muted uppercase">
              Annulées
            </p>
          ) : null}
          {past.map((b: Booking) => (
            <article key={b.id} className="rounded-2xl bg-raised p-4 opacity-70">
              <p className="font-medium">{b.experienceTitle}</p>
              <p className="text-sm text-muted">{formatDate(b.date)}</p>
            </article>
          ))}
        </div>
      )}
    </div>
  );
}

function Empty({
  icon,
  title,
  body,
  action,
  onClick,
}: {
  icon: Parameters<typeof Hi>[0]["icon"];
  title: string;
  body: string;
  action?: string;
  onClick?: () => void;
}) {
  return (
    <div className="mx-auto flex max-w-sm flex-col items-center px-6 py-20 text-center">
      <span className="inline-flex size-14 items-center justify-center rounded-full bg-raised text-muted">
        <Hi icon={icon} size={24} />
      </span>
      <h2 className="mt-4 font-display text-2xl font-medium">{title}</h2>
      <p className="mt-2 text-sm text-muted">{body}</p>
      {action && onClick ? (
        <Button className="mt-6" onClick={onClick}>
          {action}
        </Button>
      ) : null}
    </div>
  );
}
