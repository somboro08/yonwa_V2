import { useEffect, useState } from "react";
import { toast } from "sonner";
import { createFileRoute, Link } from "@tanstack/react-router";
import { ArrowLeft01Icon, Calendar03Icon, Clock01Icon, UserGroupIcon } from "@/lib/hi";
import { Hi } from "@/lib/icons";
import { useYonwa, type YonwaState } from "@/lib/yonwa/store";
import type { Booking } from "@/lib/yonwa/types";
import { formatDate, formatFcfa } from "@/lib/yonwa/format";
import { Button } from "@/components/ui/button";
import { loadTicketsForBooking } from "@/lib/yonwa/supabase";
import type { Ticket } from "@/lib/yonwa/types";

export const Route = createFileRoute("/ticket/$id")({ component: TicketPage });

function TicketPage() {
  const { id } = Route.useParams();
  const bookings = useYonwa((s: YonwaState) => s.bookings);
  const booking = bookings.find((b: Booking) => b.id === id) ?? bookings[0];
  const [tickets, setTickets] = useState<Ticket[]>([]);
  const [ticketsLoading, setTicketsLoading] = useState(false);

  useEffect(() => {
    if (!booking?.id) return;
    let alive = true;
    setTicketsLoading(true);
    void loadTicketsForBooking(booking.id)
      .then((items) => {
        if (alive) setTickets(items);
      })
      .finally(() => {
        if (alive) setTicketsLoading(false);
      });
    return () => {
      alive = false;
    };
  }, [booking?.id]);

  if (!booking) {
    return (
      <div className="px-6 py-16 text-center">
        <p className="font-display text-2xl">Ticket introuvable</p>
        <Link to="/bookings" className="mt-4 inline-block text-sm text-primary">
          Voir mes réservations
        </Link>
      </div>
    );
  }

  const qrValue = tickets[0]?.ticketCode ?? `YONWA-${booking.id}`;
  const qrUrl = `https://api.qrserver.com/v1/create-qr-code/?size=200x200&data=${encodeURIComponent(qrValue)}`;

  return (
    <div className="px-4 pt-6 md:px-8">
      <div className="mx-auto max-w-md">
        <Link to="/bookings" className="inline-flex items-center gap-2 text-sm text-muted hover:text-fg">
          <Hi icon={ArrowLeft01Icon} size={16} />
          Retour aux réservations
        </Link>

        <div className="mt-6 overflow-hidden rounded-[32px] bg-surface shadow-[var(--shadow-border)] border border-border">
          <div className="relative h-28 w-full">
            <img src={booking.experienceImageUrl} alt="" className="h-full w-full object-cover" />
            <div className="absolute inset-0 bg-linear-to-t from-surface via-surface/40 to-transparent" />
            <div className="absolute top-4 right-4 rounded-full bg-primary/90 px-3 py-1 text-xs font-semibold text-primary-fg uppercase backdrop-blur-sm">
              <span className="mr-1 inline-flex size-5 items-center justify-center rounded-md bg-white/20 text-[10px] font-black">Y</span>yonwa · {booking.status}
            </div>
          </div>

          <div className="p-4">
            <h1 className="font-display text-xl font-medium">{booking.experienceTitle}</h1>
            <p className="mt-1 text-xs text-muted">Réservé par {booking.fullName}</p>

            <div className="mt-6 flex justify-center rounded-2xl bg-white p-4 shadow-inner">
              {ticketsLoading ? (
                <div className="size-36 animate-pulse rounded-xl bg-raised" />
              ) : (
                <img src={qrUrl} alt="QR Code Ticket" className="size-36 object-contain" />
              )}
            </div>
            <p className="mt-2 text-center text-[11px] font-mono tracking-widest text-muted">{ticketsLoading ? "Génération du QR…" : tickets[0]?.ticketCode ?? `RÉSERVATION #${booking.id.slice(0, 8).toUpperCase()}`}</p>
            {!ticketsLoading && !tickets.length ? <p className="mt-2 text-center text-xs text-muted">Le QR définitif sera disponible après confirmation du paiement.</p> : null}

            <div className="my-3 flex items-center justify-between">{Array.from({ length: 24 }, (_, index) => <span key={index} className="size-1 rounded-full bg-border" />)}</div>
            <div className="mt-2 space-y-2 rounded-2xl bg-raised p-3 text-sm">
              <div className="flex items-center justify-between">
                <span className="inline-flex items-center gap-2 text-muted">
                  <Hi icon={Calendar03Icon} size={16} />
                  Date
                </span>
                <span className="font-medium">{formatDate(booking.date)}</span>
              </div>
              <div className="flex items-center justify-between">
                <span className="inline-flex items-center gap-2 text-muted">
                  <Hi icon={Clock01Icon} size={16} />
                  Horaire
                </span>
                <span className="font-medium">{booking.slot}</span>
              </div>
              <div className="flex items-center justify-between">
                <span className="inline-flex items-center gap-2 text-muted">
                  <Hi icon={UserGroupIcon} size={16} />
                  Participants
                </span>
                <span className="font-medium">{booking.participants} personne(s)</span>
              </div>
              <div className="flex items-center justify-between pt-2 border-t border-border">
                <span className="text-muted">Montant réglé</span>
                <span className="font-display text-lg font-semibold tabular-nums text-primary">{formatFcfa(booking.totalFcfa)}</span>
              </div>
            </div>

            <div className="mt-6 flex gap-3">
              <Button className="flex-1" onClick={() => window.print()}>
                Télécharger / PDF
              </Button>
              <Button variant="outline" className="flex-1" onClick={() => { const share = { title: `Billet Yonwa · ${booking.experienceTitle}`, text: tickets[0]?.ticketCode ?? '', url: window.location.href }; if (navigator.share) void navigator.share(share).catch(() => undefined); else void navigator.clipboard.writeText(`${share.title}\n${share.text}\n${share.url}`).then(() => toast.success('Lien du billet copié.')); }}>
                Partager
              </Button>
            </div>
          </div>
        </div>
      </div>
    </div>
  );
}
