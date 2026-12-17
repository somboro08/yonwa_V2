import { useState, useEffect } from "react";
import { createFileRoute, Link, useNavigate } from "@tanstack/react-router";
import {
  ArrowLeft01Icon,
  ArrowRight01Icon,
  Cancel01Icon,
  Clock01Icon,
  FavouriteIcon,
  StarIcon,
  UserGroupIcon,
} from "@/lib/hi";
import { Hi } from "@/lib/icons";
import { toast } from "sonner";
import { REVIEWS } from "@/lib/yonwa/data";
import { formatFcfa } from "@/lib/yonwa/format";
import { useYonwa, type YonwaState } from "@/lib/yonwa/store";
import { Button } from "@/components/ui/button";
import { Input, Label } from "@/components/ui/input";
import { CategoryBadge } from "@/components/ui/badge";
import { ExperienceCard } from "@/components/experience-card";
import { ExperienceMap } from "@/components/experience-map";
import { ArtisanMediaSection } from "@/components/artisan-media-section";
import { ExperienceDetailSkeleton } from "@/components/skeleton";
import { createReviewInDb, loadReviews, createBookingInDb, loadAvailableSlots, loadExperienceById } from "@/lib/yonwa/supabase";
import type { Booking, Review } from "@/lib/yonwa/types";
import { cn } from "@/lib/utils";
import { LoaderCircle } from "lucide-react";

export const Route = createFileRoute("/experience/$id")({
  loader: ({ params }) => loadExperienceById(params.id),
  // Le squelette remplace la page precedente pendant la requete : sans cela
  // la liste reste affichee 2-3 s et donne l'impression d'un rechargement.
  pendingComponent: ExperienceDetailSkeleton,
  // Donneefraiche 60 s : revenir sur une fiche deja visitee est instantane.
  staleTime: 60_000,
  gcTime: 5 * 60_000,
  head: ({ loaderData, params }) => {
    const experience = loaderData;
    const description = experience?.tagline || experience?.description ||
      "Rencontrez un artisan local et réservez une expérience culturelle authentique au Bénin.";
    return {
      meta: [
        { title: experience ? `${experience.title} à ${experience.city} | Yonwa` : "Expérience culturelle au Bénin | Yonwa" },
        { name: "description", content: description.slice(0, 160) },
        { property: "og:title", content: experience ? `${experience.title} | Yonwa` : "Expérience culturelle au Bénin | Yonwa" },
        { property: "og:description", content: description.slice(0, 200) },
        ...(experience?.images[0] ? [{ property: "og:image", content: experience.images[0] }] : []),
      ],
      links: [{ rel: "canonical", href: `https://yonwa.korogone.site/experience/${encodeURIComponent(params.id)}` }],
    };
  },
  component: ExperiencePage,
});

function ExperiencePage() {
  const { id } = Route.useParams();
  const navigate = useNavigate();
  const user = useYonwa((s: YonwaState) => s.user);
  const setAuth = useYonwa((s: YonwaState) => s.setAuthOpen);
  const fav = useYonwa((s: YonwaState) => s.favorites.includes(id));
  const toggleFav = useYonwa((s: YonwaState) => s.toggleFavorite);
  const addBooking = useYonwa((s: YonwaState) => s.addBooking);
  const experiences = useYonwa((s: YonwaState) => s.experiences);
  const loadedExperience = Route.useLoaderData();
  const exp = experiences.find((experience) => experience.id === id) ?? loadedExperience;

  const [img, setImg] = useState(0);
  const [galleryOpen, setGalleryOpen] = useState(false);
  const [touchStartX, setTouchStartX] = useState<number | null>(null);
  const [open, setOpen] = useState(false);
  const [name, setName] = useState(user?.displayName ?? "");
  const [phone, setPhone] = useState(user?.phone ?? "");
  const [date, setDate] = useState("");
  const [slot, setSlot] = useState("09:00");
  const [availableSlots, setAvailableSlots] = useState(["09:00", "14:00"]);
  const [n, setN] = useState(1);
  const [pay, setPay] = useState<"espèces" | "mobile">("mobile");

  const [rating, setRating] = useState(5);
  const [comment, setComment] = useState("");
  const [localReviews, setLocalReviews] = useState<Review[]>([]);
  const [reviewSubmitting, setReviewSubmitting] = useState(false);
  const [bookingSubmitting, setBookingSubmitting] = useState(false);
  const [bookingNavigation, setBookingNavigation] = useState(false);

  useEffect(() => {
    setImg(0);
    setGalleryOpen(false);
  }, [exp?.id]);

  useEffect(() => {
    if (exp?.id) {
      loadReviews(exp.id).then((fetched) => {
        if (fetched.length) setLocalReviews(fetched);
        else setLocalReviews(REVIEWS.filter((r) => r.experienceId === exp.id));
      });
    }
  }, [exp?.id]);

  useEffect(() => {
    if (!exp?.guideId || !date) return;
    void loadAvailableSlots(exp.guideId, date, exp.id).then((slots) => {
      if (!slots.length) return;
      setAvailableSlots(slots);
      setSlot((current) => slots.includes(current) ? current : slots[0]);
    });
  }, [date, exp?.guideId, exp?.id]);

  if (!exp) {
    return (
      <div className="px-6 py-16 text-center">
        <p className="font-display text-2xl">Expérience introuvable</p>
        <Link to="/explore" className="mt-4 inline-block text-sm text-primary">
          Retour à l’exploration
        </Link>
      </div>
    );
  }

  const reviews = localReviews.length
    ? localReviews
    : REVIEWS.filter((r) => r.experienceId === exp.id);
  const similar = experiences
    .filter((experience) => experience.id !== exp.id && (experience.category === exp.category || experience.city === exp.city))
    .slice(0, 3);
  const total = exp.priceFcfa * n;
  const item = exp;
  const media = exp.images.length
    ? exp.images
    : ["https://images.unsplash.com/photo-1516450360452-9312f5e86fc7?auto=format&fit=crop&w=1600&q=85"];

  function moveImage(delta: number) {
    setImg((current) => (current + delta + media.length) % media.length);
  }

  async function goToBooking() {
    if (!user) {
      setAuth(true);
      return;
    }
    if (!exp) return;
    setBookingNavigation(true);
    try {
      await navigate({ to: "/buy/$id", params: { id: exp.id } });
    } catch (error) {
      setBookingNavigation(false);
      toast.error(error instanceof Error ? error.message : "Impossible d’ouvrir la réservation.");
    }
  }

  async function book() {
    if (!user) {
      setAuth(true);
      return;
    }
    if (!name.trim() || !phone.trim() || !date) {
      toast("Complète nom, téléphone et date.");
      return;
    }
    setBookingSubmitting(true);
    let created: Booking | null = null;
    try {
      created = await createBookingInDb({
        experienceId: item.id,
        experienceTitle: item.title,
        experienceImageUrl: item.images[0],
        fullName: name.trim(),
        phone: phone.trim(),
        participants: n,
        date,
        slot,
        totalFcfa: item.priceFcfa * n,
        paymentMethod: pay,
        userId: user.id,
      });
      if (!created) throw new Error("La réservation n’a pas pu être enregistrée. Réessaie.");
      addBooking(created);
      setOpen(false);
      toast("Réservation créée. Le paiement sera confirmé par Yonwa.");
      await navigate({ to: "/ticket/$id", params: { id: created.id } });
    } catch (error) {
      toast.error(error instanceof Error ? error.message : "La réservation a échoué.");
    } finally {
      setBookingSubmitting(false);
    }
  }

  /** Galerie photo façon Luma : visuel carré arrondi en colonne gauche.
   *  Desktop : aspect-square + object-cover (recadrage minimal, comme la
   *  référence). Le détail intégral reste visible dans la lightbox
   *  (object-contain) + miniatures. */
  const gallery = (desktop: boolean) => (
    <div
      className={cn(
        "relative",
        desktop && "overflow-hidden rounded-2xl bg-raised",
      )}
      onTouchStart={(event) => setTouchStartX(event.touches[0]?.clientX ?? null)}
      onTouchEnd={(event) => {
        if (touchStartX === null) return;
        const endX = event.changedTouches[0]?.clientX ?? touchStartX;
        const distance = endX - touchStartX;
        if (Math.abs(distance) > 45) moveImage(distance > 0 ? -1 : 1);
        setTouchStartX(null);
      }}
    >
      <button
        type="button"
        onClick={() => setGalleryOpen(true)}
        className={cn(
          "block w-full cursor-zoom-in overflow-hidden",
          desktop ? "aspect-square" : "h-[42vh] min-h-[280px] md:h-[52vh]",
        )}
        aria-label="Ouvrir la galerie photos"
      >
        <img
          src={media[img]}
          alt={`${exp.title} — photo ${img + 1}`}
          className={cn(
            "w-full",
            desktop ? "aspect-square object-cover" : "h-full object-cover",
          )}
        />
      </button>
      {desktop ? null : (
        <div className="pointer-events-none absolute inset-0 bg-linear-to-t from-bg via-transparent to-navy/20" />
      )}
      <div className="absolute top-4 right-4">
        <button
          type="button"
          onClick={() => toggleFav(exp.id)}
          className="inline-flex size-11 items-center justify-center rounded-full bg-navy/40 text-white backdrop-blur-sm"
          aria-label="Favori"
        >
          <Hi
            icon={FavouriteIcon}
            size={18}
            className={fav ? "text-primary" : ""}
          />
        </button>
      </div>
      {media.length > 1 ? (
        <>
          <button
            type="button"
            onClick={() => moveImage(-1)}
            className="absolute top-1/2 left-4 inline-flex size-10 -translate-y-1/2 items-center justify-center rounded-full bg-navy/40 text-white backdrop-blur-sm"
            aria-label="Photo précédente"
          >
            <Hi icon={ArrowLeft01Icon} size={19} />
          </button>
          <button
            type="button"
            onClick={() => moveImage(1)}
            className="absolute top-1/2 right-4 inline-flex size-10 -translate-y-1/2 items-center justify-center rounded-full bg-navy/40 text-white backdrop-blur-sm"
            aria-label="Photo suivante"
          >
            <Hi icon={ArrowRight01Icon} size={19} />
          </button>
        </>
      ) : null}
      {media.length > 1 ? (
        <div className="absolute inset-x-0 bottom-6 flex justify-center gap-1.5">
          {media.map((_, i) => (
            <button
              key={i}
              type="button"
              onClick={() => setImg(i)}
              className={
                i === img
                  ? "h-1.5 w-6 rounded-full bg-white"
                  : "h-1.5 w-2 rounded-full bg-white/50"
              }
            />
          ))}
        </div>
      ) : null}
    </div>
  );

  const thumbs = (desktop: boolean) =>
    media.length > 1 ? (
      <div className={cn(desktop ? "grid grid-cols-4 gap-2" : "mx-auto flex max-w-3xl gap-2 overflow-x-auto px-4 py-3 md:px-8")}>
        {media.map((src, i) => (
          <button
            key={`${src}-${i}`}
            type="button"
            onClick={() => setImg(i)}
            className={cn(
              "shrink-0 overflow-hidden rounded-xl border-2 transition-opacity",
              desktop ? "aspect-square w-full" : "size-16 md:size-20",
              i === img ? "border-primary opacity-100" : "border-transparent opacity-60 hover:opacity-100",
            )}
            aria-label={`Afficher la photo ${i + 1}`}
          >
            <img src={src} alt="" className="h-full w-full object-cover" />
          </button>
        ))}
      </div>
    ) : null;

  /** Colonne droite desktop façon Luma : titre, metas, statut, à propos,
   *  lieu, avis, similaires. Le mobile garde sa mise en page existante. */
  const content = (desktop: boolean) => (
    <div className={cn(desktop ? "min-w-0" : "mx-auto max-w-3xl px-4 pb-28 md:px-8")}>
      {/* Titre façon Luma */}
      <h1 className={cn("font-display font-bold text-fg", desktop ? "text-4xl xl:text-5xl" : "mt-3 text-3xl md:text-4xl")}>
        {exp.title}
      </h1>
      <p className="mt-2 text-[15px] text-muted">{exp.tagline}</p>

      {/* Lignes meta façon Luma : date · lieu */}
      <div className="mt-5 space-y-3">
        <div className="flex items-center gap-3">
          <span className="inline-flex size-9 shrink-0 items-center justify-center rounded-lg bg-raised text-muted">
            <Hi icon={Clock01Icon} size={17} />
          </span>
          <div className="text-sm">
            <p className="font-bold">{exp.duration}</p>
            <p className="text-xs text-muted">{exp.groupSize}</p>
          </div>
        </div>
        <div className="flex items-center gap-3">
          <span className="inline-flex size-9 shrink-0 items-center justify-center rounded-lg bg-raised text-muted">
            <Hi icon={UserGroupIcon} size={17} />
          </span>
          <div className="text-sm">
            <p className="font-bold">{exp.city}</p>
            <p className="text-xs text-muted">
              <CategoryBadge category={exp.category} city={exp.city} />
            </p>
          </div>
        </div>
        <div className="flex items-center gap-3">
          <span className="inline-flex size-9 shrink-0 items-center justify-center rounded-lg bg-raised text-primary">
            <Hi icon={StarIcon} size={17} />
          </span>
          <div className="text-sm">
            <p className="font-bold tabular-nums">
              {exp.rating.toFixed(1)} <span className="font-normal text-muted">({exp.reviewCount} avis · {exp.bookingsCount} participations)</span>
            </p>
          </div>
        </div>
      </div>

      {/* Carte statut façon Luma */}
      <div className="mt-5 rounded-2xl bg-raised p-4">
        <div className="flex items-center justify-between gap-3">
          <div>
            <p className="text-xs text-muted">À partir de</p>
            <p className="text-xl font-bold tabular-nums">{formatFcfa(exp.priceFcfa)}</p>
            <p className="text-xs text-muted">par personne · annulation flexible</p>
          </div>
          {desktop ? (
            <Button size="lg" onClick={goToBooking} disabled={bookingNavigation}>
              {bookingNavigation ? <><LoaderCircle className="size-4 animate-spin" /> Ouverture…</> : "Réserver"}
            </Button>
          ) : null}
        </div>
      </div>

      {/* Organisé par */}
      <div className="mt-5">
        <p className="text-xs text-muted">Organisé par</p>
        <Link
          to="/artisan/$id"
          params={{ id: exp.guideId }}
          className="mt-2 flex items-center gap-3 rounded-2xl bg-surface p-3 shadow-[var(--shadow-border)]"
        >
          <span className="inline-flex size-11 items-center justify-center rounded-full bg-primary text-sm font-bold text-primary-fg">
            {exp.guideName.slice(0, 1)}
          </span>
          <span className="min-w-0">
            <span className="block truncate text-sm font-bold">{exp.guideName}</span>
            <span className="block truncate text-xs text-muted">{exp.guideBio}</span>
          </span>
        </Link>
      </div>

      <section className="mt-8">
        <h2 className="font-display text-xl font-bold">À propos</h2>
        <p className="mt-2 text-[15px] leading-relaxed text-fg/90">
          {exp.description}
        </p>
        <ul className="mt-4 flex flex-wrap gap-2">
          {exp.includes.map((x) => (
            <li
              key={x}
              className="rounded-full bg-raised px-3 py-1.5 text-xs font-medium text-muted"
            >
              {x}
            </li>
          ))}
        </ul>
      </section>

      <section className="mt-8">
        <p className="text-xs text-muted">Lieu</p>
        <h2 className="mt-1 font-display text-xl font-bold">Où se trouve l'expérience ?</h2>
        <p className="mt-1 text-sm text-muted">Retrouve le lieu avant de réserver ton immersion.</p>
        <div className="mt-3">
          <ExperienceMap
            latitude={exp.latitude}
            longitude={exp.longitude}
            title={exp.title}
            city={exp.city}
          />
        </div>
      </section>

      {/* Section Contenu de l'Artisan (Format 9:16) */}
      <ArtisanMediaSection artisanId={exp.guideId} artisanName={exp.guideName} />

      <section className="mt-8">
        <div className="flex items-center justify-between">
          <h2 className="font-display text-xl font-bold">Avis ({reviews.length})</h2>
        </div>
        <div className="mt-3 space-y-3">
          {reviews.map((r) => (
            <article
              key={r.id}
              className="rounded-2xl bg-surface p-4 shadow-[var(--shadow-border)]"
            >
              <div className="flex items-center justify-between">
                <p className="text-sm font-bold">{r.author}</p>
                <div className="flex items-center gap-1 text-xs text-primary">
                  <Hi icon={StarIcon} size={14} />
                  <span>{r.rating}/5</span>
                </div>
              </div>
              <p className="mt-1 text-sm text-muted">{r.comment}</p>
            </article>
          ))}
        </div>

        <div className="mt-4 rounded-2xl bg-surface p-4 shadow-[var(--shadow-border)]">
          <h3 className="text-sm font-bold">Laisser un avis</h3>
          <div className="mt-3 flex items-center gap-2">
            {[1, 2, 3, 4, 5].map((star) => (
              <button
                key={star}
                type="button"
                onClick={() => setRating(star)}
                className={`size-8 rounded-full border text-sm font-bold ${
                  star <= rating ? "bg-primary text-primary-fg border-primary" : "bg-raised text-muted border-border"
                }`}
              >
                ★
              </button>
            ))}
          </div>
          <textarea
            value={comment}
            onChange={(e) => setComment(e.target.value)}
            placeholder="Partage ton expérience..."
            rows={2}
            className="mt-3 w-full rounded-xl bg-raised p-3 text-sm outline-none placeholder:text-faint"
          />
          <Button
            size="sm"
            className="mt-2"
            onClick={async () => {
              if (!user) {
                setAuth(true);
                return;
              }
              if (!comment.trim()) return;
              if (reviewSubmitting) return;
              setReviewSubmitting(true);
              try {
                const newRev = await createReviewInDb({
                  experienceId: exp.id,
                  userId: user.id,
                  rating,
                  comment: comment.trim(),
                });
                const review = newRev ?? {
                  id: `local-${Date.now()}`,
                  experienceId: exp.id,
                  author: user.displayName,
                  rating,
                  comment: comment.trim(),
                  createdAt: new Date().toISOString(),
                };
                setLocalReviews((prev) => [review, ...prev]);
                setComment("");
                toast.success(newRev ? "Avis publié avec succès !" : "Avis ajouté sur cet appareil.");
              } catch (error) {
                toast.error(
                  error instanceof Error && error.message
                    ? error.message
                    : "Erreur lors de la publication de l'avis.",
                );
              } finally {
                setReviewSubmitting(false);
              }
            }}
            disabled={reviewSubmitting || !comment.trim()}
          >
            {reviewSubmitting ? <><LoaderCircle className="size-4 animate-spin" aria-hidden="true" /> Envoi de l’avis…</> : "Publier l'avis"}
          </Button>
        </div>
      </section>

      {similar.length ? (
        <section className="mt-8">
          <h2 className="font-display text-xl font-bold">Dans le même souffle</h2>
          <div className="mt-3 grid gap-4 sm:grid-cols-2">
            {similar.map((e) => (
              <ExperienceCard key={e.id} experience={e} />
            ))}
          </div>
        </section>
      ) : null}
    </div>
  );

  /** Carte prix desktop sous la galerie (colonne gauche façon Luma). */
  const priceCard = (
    <div className="rounded-2xl bg-surface p-5 shadow-[var(--shadow-border)]">
      <p className="text-xs text-muted">À partir de</p>
      <p className="mt-1 text-2xl font-bold tabular-nums">{formatFcfa(exp.priceFcfa)}</p>
      <p className="text-xs text-muted">par personne</p>
      <Button className="mt-4 w-full" size="lg" onClick={goToBooking} disabled={bookingNavigation}>
        {bookingNavigation ? <><LoaderCircle className="size-4 animate-spin" /> Ouverture…</> : "Réserver"}
      </Button>
      <p className="mt-2 text-center text-xs text-muted">Confirmation rapide · paiement à la réservation</p>
    </div>
  );

  return (
    <div>
      {/* Mobile : une seule colonne, barre de réservation fixée en bas */}
      <div className="lg:hidden">
        {gallery(false)}
        {thumbs(false)}
        {content(false)}
      </div>

      {/* Desktop façon Luma : visuel + prix à gauche (sticky), contenu à droite */}
      <div className="mx-auto hidden max-w-[1200px] px-8 pt-6 pb-12 lg:grid lg:grid-cols-[360px_minmax(0,1fr)] lg:gap-10">
        <aside className="min-w-0 self-start lg:sticky lg:top-32 lg:space-y-4">
          {gallery(true)}
          {thumbs(true)}
          {priceCard}
        </aside>
        <div className="min-w-0">
          {content(true)}
        </div>
      </div>

      <div className="fixed inset-x-0 bottom-0 z-20 border-t border-border bg-bg/90 px-4 py-3 backdrop-blur-xl md:px-8 lg:hidden">
        <div className="mx-auto flex max-w-3xl items-center gap-3">
          <div>
            <p className="text-xs text-muted">À partir de</p>
            <p className="font-bold tabular-nums">{formatFcfa(exp.priceFcfa)}</p>
          </div>
          <Button className="ml-auto" size="lg" onClick={goToBooking} disabled={bookingNavigation}>
            {bookingNavigation ? <><LoaderCircle className="size-4 animate-spin" /> Ouverture…</> : "Réserver"}
          </Button>
        </div>
      </div>

      {open ? (
        <div className="fixed inset-0 z-40 flex items-end justify-center sm:items-center">
          <button
            type="button"
            className="absolute inset-0 bg-navy/40"
            aria-label="Fermer"
            onClick={() => setOpen(false)}
          />
          <div className="relative w-full max-w-md rounded-t-[28px] bg-surface p-6 sm:rounded-[28px]">
            <h2 className="font-display text-2xl font-bold">Réserver</h2>
            <p className="text-sm text-muted">{exp.title}</p>
            <div className="mt-4 space-y-3">
              <div>
                <Label htmlFor="bn">Nom</Label>
                <Input id="bn" value={name} onChange={(e) => setName(e.target.value)} />
              </div>
              <div>
                <Label htmlFor="bp">Téléphone</Label>
                <Input id="bp" value={phone} onChange={(e) => setPhone(e.target.value)} />
              </div>
              <div>
                <Label htmlFor="bd">Date</Label>
                <Input
                  id="bd"
                  type="date"
                  value={date}
                  onChange={(e) => setDate(e.target.value)}
                />
              </div>
              <div>
                <p className="mb-1.5 text-sm font-medium">Créneau</p>
                <div className="flex gap-2">
                  {availableSlots.map((s) => (
                    <button
                      key={s}
                      type="button"
                      onClick={() => setSlot(s)}
                      className={cn(
                        "h-10 flex-1 rounded-xl text-sm font-medium",
                        slot === s ? "bg-fg text-bg" : "bg-raised",
                      )}
                    >
                      {s}
                    </button>
                  ))}
                </div>
              </div>
              <div className="flex items-center justify-between">
                <p className="text-sm font-medium">Participants</p>
                <div className="flex items-center gap-3">
                  <button
                    type="button"
                    className="size-9 rounded-full bg-raised"
                    onClick={() => setN((v) => Math.max(1, v - 1))}
                  >
                    −
                  </button>
                  <span className="w-6 text-center tabular-nums">{n}</span>
                  <button
                    type="button"
                    className="size-9 rounded-full bg-raised"
                    onClick={() => setN((v) => Math.min(12, v + 1))}
                  >
                    +
                  </button>
                </div>
              </div>
              <div className="flex gap-2">
                {(["mobile", "espèces"] as const).map((p) => (
                  <button
                    key={p}
                    type="button"
                    onClick={() => setPay(p)}
                    className={cn(
                      "h-10 flex-1 rounded-xl text-sm font-medium capitalize",
                      pay === p ? "bg-fg text-bg" : "bg-raised",
                    )}
                  >
                    {p === "mobile" ? "Mobile money" : "Espèces"}
                  </button>
                ))}
              </div>
              <div className="flex items-center justify-between pt-2">
                <span className="text-sm text-muted">Total</span>
                <span className="font-bold tabular-nums">{formatFcfa(total)}</span>
              </div>
              <Button className="w-full" size="lg" onClick={book} disabled={bookingSubmitting}>
                {bookingSubmitting ? <><LoaderCircle className="size-4 animate-spin" /> Enregistrement…</> : `Confirmer · ${formatFcfa(total)}`}
              </Button>
            </div>
          </div>
        </div>
      ) : null}

      {galleryOpen ? (
        <div className="fixed inset-0 z-50 flex flex-col bg-navy/95 p-4 text-white md:p-8">
          <div className="flex items-center justify-between">
            <p className="text-sm text-white/75">
              {img + 1} / {media.length}
            </p>
            <button
              type="button"
              onClick={() => setGalleryOpen(false)}
              className="inline-flex size-11 items-center justify-center rounded-full bg-white/10"
              aria-label="Fermer la galerie"
            >
              <Hi icon={Cancel01Icon} size={20} />
            </button>
          </div>
          <div className="relative flex min-h-0 flex-1 items-center justify-center py-6">
            <img
              src={media[img]}
              alt={`${exp.title} — photo ${img + 1}`}
              className="max-h-full max-w-full rounded-2xl object-contain"
            />
            {media.length > 1 ? (
              <>
                <button
                  type="button"
                  onClick={() => moveImage(-1)}
                  className="absolute left-0 inline-flex size-11 items-center justify-center rounded-full bg-white/10 sm:left-4"
                  aria-label="Photo précédente"
                >
                  <Hi icon={ArrowLeft01Icon} size={20} />
                </button>
                <button
                  type="button"
                  onClick={() => moveImage(1)}
                  className="absolute right-0 inline-flex size-11 items-center justify-center rounded-full bg-white/10 sm:right-4"
                  aria-label="Photo suivante"
                >
                  <Hi icon={ArrowRight01Icon} size={20} />
                </button>
              </>
            ) : null}
          </div>
          {media.length > 1 ? (
            <div className="flex justify-center gap-2 overflow-x-auto pb-2">
              {media.map((src, i) => (
                <button
                  key={`gallery-${src}-${i}`}
                  type="button"
                  onClick={() => setImg(i)}
                  className={cn(
                    "size-14 shrink-0 overflow-hidden rounded-lg border-2",
                    i === img ? "border-primary" : "border-transparent opacity-60",
                  )}
                  aria-label={`Afficher la photo ${i + 1}`}
                >
                  <img src={src} alt="" className="h-full w-full object-cover" />
                </button>
              ))}
            </div>
          ) : null}
        </div>
      ) : null}
    </div>
  );
}
