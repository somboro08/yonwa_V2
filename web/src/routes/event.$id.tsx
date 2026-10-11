import { useEffect, useState } from "react";
import { createFileRoute, Link } from "@tanstack/react-router";
import { useYonwa, type YonwaState } from "@/lib/yonwa/store";
import { formatDate } from "@/lib/yonwa/format";
import { ExperienceCard } from "@/components/experience-card";
import { Button } from "@/components/ui/button";
import { Input } from "@/components/ui/input";
import { createEventComment, loadEventComments, loadEventMedia } from "@/lib/yonwa/supabase";
import type { EventComment, EventMedia } from "@/lib/yonwa/types";
import { toast } from "sonner";

export const Route = createFileRoute("/event/$id")({ component: EventPage });

function EventPage() {
  const { id } = Route.useParams();
  const event = useYonwa((s: YonwaState) => s.events.find((item) => item.id === id));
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

  return (
    <div>
      <img src={event.posterUrl} alt="" className="h-[42vh] w-full object-cover" />
      <div className="mx-auto max-w-2xl px-4 py-8 md:px-8">
        <p className="text-[11px] font-medium tracking-[0.18em] text-muted uppercase">
          {event.city} · {formatDate(event.eventDate)}
        </p>
        <h1 className="mt-2 font-display text-4xl font-medium">{event.title}</h1>
        <p className="mt-3 text-[15px] leading-relaxed text-muted">
          {event.description}
        </p>
        {media.length ? <section className="mt-8"><h2 className="font-display text-xl font-medium">Galerie de l’événement</h2><div className="mt-4 grid grid-cols-2 gap-3 sm:grid-cols-3">{media.map((item) => item.mediaType === "video" ? <video key={item.id} src={item.mediaUrl} controls className="aspect-square w-full rounded-2xl object-cover" /> : <img key={item.id} src={item.mediaUrl} alt={item.title ?? event.title} className="aspect-square w-full rounded-2xl object-cover" />)}</div></section> : null}
        <section className="mt-8 rounded-3xl bg-surface p-5 shadow-[var(--shadow-border)]"><h2 className="font-display text-xl font-medium">La communauté en parle</h2>{comments.length ? <div className="mt-4 space-y-3">{comments.map((item) => <div key={item.id} className="rounded-2xl bg-raised p-3"><div className="flex justify-between gap-3 text-xs"><span className="font-medium">{item.author}</span><span className="text-muted">{new Date(item.createdAt).toLocaleDateString("fr-FR")}</span></div><p className="mt-1 text-sm text-muted">{item.content}</p></div>)}</div> : <p className="mt-3 text-sm text-muted">Sois le premier à partager ton regard.</p>}<div className="mt-4 flex gap-2"><Input value={comment} onChange={(e) => setComment(e.target.value)} placeholder="Écris un commentaire…" /><Button onClick={async () => { if (!user) { setAuth(true); return; } if (!comment.trim()) return; try { const item = await createEventComment(id, user.id, comment); setComments((items) => [item, ...items]); setComment(""); } catch (error) { toast.error(error instanceof Error ? error.message : "Commentaire impossible."); } }}>Publier</Button></div></section>
        <h2 className="mt-10 font-display text-xl font-medium">
          Autour de {event.city}
        </h2>
        <div className="mt-4 grid gap-4 sm:grid-cols-2">
          {nearby.map((e) => (
            <ExperienceCard key={e.id} experience={e} />
          ))}
        </div>
      </div>
    </div>
  );
}
