import { useEffect, useState } from "react";
import { createFileRoute, Link } from "@tanstack/react-router";
import { useYonwa, type YonwaState } from "@/lib/yonwa/store";
import { formatDate } from "@/lib/yonwa/format";
import { ExperienceCard } from "@/components/experience-card";
import { EventDetailSkeleton } from "@/components/skeleton";
import { Button } from "@/components/ui/button";
import { Input } from "@/components/ui/input";
import { createEventComment, loadEventComments, loadEventMedia, loadEvents } from "@/lib/yonwa/supabase";
import type { EventComment, EventMedia } from "@/lib/yonwa/types";
import { toast } from "sonner";

export const Route = createFileRoute("/event/$id")({
  loader: async ({ params }) => (await loadEvents()).find((item) => item.id === params.id) ?? null,
  pendingComponent: EventDetailSkeleton,
  staleTime: 60_000,
  gcTime: 5 * 60_000,
  head: ({ loaderData, params }) => {
    const description = loaderData?.description || loaderData?.subtitle ||
      "Découvrez un événement culturel au Bénin et préparez votre visite avec Yonwa.";
    return {
      meta: [
        { title: loaderData ? `${loaderData.title} à ${loaderData.city} | Yonwa` : "Événement culturel au Bénin | Yonwa" },
        { name: "description", content: description.slice(0, 160) },
        { property: "og:title", content: loaderData ? `${loaderData.title} | Yonwa` : "Événement culturel au Bénin | Yonwa" },
        { property: "og:description", content: description.slice(0, 200) },
        ...(loaderData?.posterUrl ? [{ property: "og:image", content: loaderData.posterUrl }] : []),
      ],
      links: [{ rel: "canonical", href: `https://yonwa.korogone.site/event/${encodeURIComponent(params.id)}` }],
    };
  },
  component: EventPage,
});

function EventPage() {
  const { id } = Route.useParams();
  const event = useYonwa((s: YonwaState) => s.events.find((item) => item.id === id)) ?? Route.useLoaderData();
  const experiences = useYonwa((s: YonwaState) => s.experiences);
  const user = useYonwa((s: YonwaState) => s.user);
  const setAuth = useYonwa((s: YonwaState) => s.setAuthOpen);
  const [media, setMedia] = useState<EventMedia[]>([]);
  const [comments, setComments] = useState<EventComment[]>([]);
  const [comment, setComment] = useState("");
  useEffect(() => { void loadEventMedia(id).then(setMedia); void loadEventComments(id).then(setComments); }, [id]);
  if (!event) {
    return (
      <div className="px-6 py-16 text-center">
        <p>Événement introuvable</p>
        <Link to="/" className="mt-3 inline-block text-sm text-primary">
          Accueil
        </Link>
      </div>
    );
  }
  const nearby = experiences.filter((e) => e.city === event.city).slice(0, 4);

  async function publishComment() {
    if (!user) {
      setAuth(true);
      return;
    }
    if (!comment.trim()) return;
    try {
      const item = await createEventComment(id, user.id, comment);
      setComments((items) => [item, ...items]);
      setComment("");
    } catch (error) {
      toast.error(error instanceof Error ? error.message : "Commentaire impossible.");
    }
  }

  const cover = (
    <div className="overflow-hidden rounded-2xl bg-raised">
      <img src={event.posterUrl} alt={event.title} className="aspect-square w-full object-cover" />
    </div>
  );

  const manageCard = (
    <div className="rounded-2xl bg-raised p-4">
      <p className="text-sm font-bold">{formatDate(event.eventDate)}</p>
      <p className="mt-1 text-xs text-muted">{event.city} · entrée libre selon l'organisateur</p>
      <Button className="mt-3 w-full" size="lg" onClick={() => setComment("")}>
        Participer
      </Button>
    </div>
  );

  const right = (
    <div className="min-w-0">
      <p className="text-[11px] font-medium tracking-[0.18em] text-muted uppercase">
        {event.city} · {formatDate(event.eventDate)}
      </p>
      <h1 className="mt-2 font-display text-4xl font-bold xl:text-5xl">{event.title}</h1>
      {event.subtitle ? (
        <p className="mt-2 text-[15px] text-muted">{event.subtitle}</p>
      ) : null}

      <div className="mt-5 space-y-3">
        <div className="flex items-center gap-3">
          <span className="inline-flex size-9 shrink-0 items-center justify-center rounded-lg bg-raised text-xs font-bold text-muted">
            {formatDate(event.eventDate).slice(0, 2)}
          </span>
          <div className="text-sm">
            <p className="font-bold">{formatDate(event.eventDate)}</p>
            <p className="text-xs text-muted">Ajoute la date à ton agenda</p>
          </div>
        </div>
        <div className="flex items-center gap-3">
          <span className="inline-flex size-9 shrink-0 items-center justify-center rounded-lg bg-raised text-muted">
            ⌖
          </span>
          <div className="text-sm">
            <p className="font-bold">{event.city}</p>
            <p className="text-xs text-muted">Lieu précisé par l'organisateur le jour J</p>
          </div>
        </div>
      </div>

      <div className="mt-5 rounded-2xl bg-raised p-4">
        <p className="text-sm font-bold">Tu viens ?</p>
        <p className="mt-1 text-xs text-muted">Rejoins la communauté sur place et partage tes photos après l'événement.</p>
      </div>

      <p className="mt-6 text-[15px] leading-relaxed text-muted">
        {event.description}
      </p>
      {media.length ? <section className="mt-8"><h2 className="font-display text-xl font-bold">Galerie de l’événement</h2><div className="mt-4 grid grid-cols-2 gap-3 sm:grid-cols-3">{media.map((item) => item.mediaType === "video" ? <video key={item.id} src={item.mediaUrl} controls className="aspect-square w-full rounded-2xl object-cover" /> : <img key={item.id} src={item.mediaUrl} alt={item.title ?? event.title} className="aspect-square w-full rounded-2xl object-cover" />)}</div></section> : null}
      <section className="mt-8 rounded-3xl bg-surface p-5 shadow-[var(--shadow-border)]"><h2 className="font-display text-xl font-bold">La communauté en parle</h2>{comments.length ? <div className="mt-4 space-y-3">{comments.map((item) => <div key={item.id} className="rounded-2xl bg-raised p-3"><div className="flex justify-between gap-3 text-xs"><span className="font-medium">{item.author}</span><span className="text-muted">{new Date(item.createdAt).toLocaleDateString("fr-FR")}</span></div><p className="mt-1 text-sm text-muted">{item.content}</p></div>)}</div> : <p className="mt-3 text-sm text-muted">Sois le premier à partager ton regard.</p>}<div className="mt-4 flex gap-2"><Input value={comment} onChange={(e) => setComment(e.target.value)} placeholder="Écris un commentaire…" /><Button onClick={publishComment}>Publier</Button></div></section>
      <h2 className="mt-10 font-display text-xl font-bold">
        Autour de {event.city}
      </h2>
      <div className="mt-4 grid gap-4 sm:grid-cols-2">
        {nearby.map((e) => (
          <ExperienceCard key={e.id} experience={e} />
        ))}
      </div>
    </div>
  );

  return (
    <div>
      {/* Mobile : une seule colonne */}
      <div className="lg:hidden">
        <img src={event.posterUrl} alt="" className="h-[42vh] w-full object-cover" />
        <div className="mx-auto max-w-2xl px-4 py-8 md:px-8">
          {right}
        </div>
      </div>

      {/* Desktop façon Luma : visuel carré à gauche (sticky), contenu à droite */}
      <div className="mx-auto hidden max-w-[1200px] px-8 pt-6 pb-12 lg:grid lg:grid-cols-[360px_minmax(0,1fr)] lg:gap-10">
        <aside className="min-w-0 space-y-4 self-start lg:sticky lg:top-32">
          {cover}
          {manageCard}
          <div className="rounded-2xl bg-surface p-4 shadow-[var(--shadow-border)]">
            <p className="text-xs text-muted">Organisé par</p>
            <p className="mt-1 text-sm font-bold">Équipe Yonwa · {event.city}</p>
          </div>
        </aside>
        <div className="min-w-0">{right}</div>
      </div>
    </div>
  );
}
