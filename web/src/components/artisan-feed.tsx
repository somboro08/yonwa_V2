import { useEffect, useState } from "react";
import { Link } from "@tanstack/react-router";
import { ArrowRight01Icon } from "@/lib/hi";
import { Hi } from "@/lib/icons";
import { Eye, Heart, MessageCircle, Play } from "lucide-react";
import type { ImmersiveContent } from "@/lib/yonwa/types";
import { isSupabaseConfigured, loadPublicImmersiveFeed } from "@/lib/yonwa/supabase";
import { ImmersiveGalleryModal, MOCK_IMMERSIVE_ITEMS } from "./immersive-gallery";
import { Reveal } from "./reveal";
import { cn } from "@/lib/utils";

function formatCount(n: number): string {
  if (n >= 1000) {
    const v = (n / 1000).toFixed(1).replace(".", ",").replace(",0", "");
    return `${v} k`;
  }
  return `${n}`;
}

function formatDuration(totalSeconds?: number): string | null {
  if (!totalSeconds) return null;
  const m = Math.floor(totalSeconds / 60);
  const s = Math.round(totalSeconds % 60);
  return `${m}:${String(s).padStart(2, "0")}`;
}

/**
 * Section d'accueil « Créations d'artisans » : affiche directement les
 * vidéos et photos publiées par les artisans (feed public Supabase, repli
 * local hors-ligne). Un clic ouvre la visionneuse plein écran existante
 * (réactions, commentaires, téléchargement).
 */
export function ArtisanFeed() {
  const [items, setItems] = useState<ImmersiveContent[]>([]);
  const [loading, setLoading] = useState(true);
  const [openIndex, setOpenIndex] = useState<number | null>(null);

  useEffect(() => {
    let dead = false;
    (async () => {
      try {
        if (isSupabaseConfigured()) {
          const data = await loadPublicImmersiveFeed(12);
          if (!dead) setItems(data.length ? data : MOCK_IMMERSIVE_ITEMS);
        } else if (!dead) {
          setItems(MOCK_IMMERSIVE_ITEMS);
        }
      } catch {
        if (!dead) setItems(MOCK_IMMERSIVE_ITEMS);
      } finally {
        if (!dead) setLoading(false);
      }
    })();
    return () => {
      dead = true;
    };
  }, []);

  return (
    <section className="mt-12" aria-label="Créations des artisans">
      <Reveal>
        <div className="flex items-end justify-between gap-3">
          <div>
            <h2 className="font-display text-2xl font-medium md:text-3xl">
              Créations d'artisans
            </h2>
            <p className="mt-1 text-sm text-muted">
              Vidéos et photos publiées par les artisans — regardez, réagissez, commentez.
            </p>
          </div>
          <Link
            to="/series"
            className="inline-flex shrink-0 items-center gap-1 text-sm font-bold text-primary"
          >
            Tout voir
            <Hi icon={ArrowRight01Icon} size={15} />
          </Link>
        </div>
      </Reveal>
      <Reveal delay={80}>
        {loading ? (
          <div className="mt-4 grid grid-cols-2 gap-3 sm:grid-cols-3 xl:grid-cols-4">
            {Array.from({ length: 8 }).map((_, i) => (
              <div key={i} className="aspect-[3/4] animate-pulse rounded-2xl bg-raised" />
            ))}
          </div>
        ) : (
          <div className="mt-4 grid grid-cols-2 gap-3 sm:grid-cols-3 xl:grid-cols-4">
            {items.slice(0, 8).map((item, i) => (
              <button
                key={item.id}
                type="button"
                onClick={() => setOpenIndex(i)}
                className="group relative aspect-[3/4] overflow-hidden rounded-2xl bg-raised text-left shadow-[var(--shadow-border)]"
                aria-label={`Ouvrir : ${item.title}`}
              >
                {item.mediaType === "video" && !item.thumbnailUrl ? (
                  <video
                    src={item.mediaUrl}
                    preload="metadata"
                    muted
                    playsInline
                    className="absolute inset-0 h-full w-full object-cover"
                  />
                ) : (
                  <img
                    src={item.thumbnailUrl ?? item.mediaUrl}
                    alt={item.title}
                    loading="lazy"
                    className="absolute inset-0 h-full w-full object-cover transition-transform duration-500 group-hover:scale-105"
                  />
                )}
                <div className="pointer-events-none absolute inset-0 bg-gradient-to-b from-black/35 via-transparent to-black/75" />
                <span className="absolute top-2.5 left-2.5 rounded-full bg-black/55 px-2 py-0.5 text-[10px] font-bold text-white backdrop-blur-sm">
                  {item.mediaType === "video" ? "Vidéo" : "Photo"}
                </span>
                {item.mediaType === "video" ? (
                  <span className="absolute inset-0 flex items-center justify-center">
                    <span className="flex size-12 items-center justify-center rounded-full bg-black/55 text-white backdrop-blur-sm transition group-hover:scale-110 group-hover:bg-primary group-hover:text-primary-fg">
                      <Play className="ml-0.5 size-5 fill-current" />
                    </span>
                  </span>
                ) : null}
                {item.mediaType === "video" && formatDuration(item.durationSeconds) ? (
                  <span className="absolute right-2.5 bottom-2.5 rounded-md bg-black/65 px-1.5 py-0.5 text-[10px] font-bold text-white tabular-nums">
                    {formatDuration(item.durationSeconds)}
                  </span>
                ) : null}
                <div className="absolute inset-x-0 bottom-0 p-3">
                  <p className="line-clamp-2 text-[13px] leading-snug font-bold text-white">
                    {item.title}
                  </p>
                  <p className="mt-0.5 truncate text-[11px] text-white/75">
                    {item.artisanName ?? "Artisan Yonwa"}
                  </p>
                  <div className="mt-1.5 flex items-center gap-3 text-[11px] font-medium text-white/80">
                    <span className="inline-flex items-center gap-1">
                      <Heart className="size-3.5" />
                      {formatCount(item.reactionCount)}
                    </span>
                    <span className="inline-flex items-center gap-1">
                      <MessageCircle className="size-3.5" />
                      {formatCount(item.commentCount)}
                    </span>
                    <span className="inline-flex items-center gap-1">
                      <Eye className="size-3.5" />
                      {formatCount(item.viewCount)}
                    </span>
                  </div>
                </div>
              </button>
            ))}
          </div>
        )}
        {!loading && items.length === 0 ? (
          <p className="mt-4 text-sm text-muted">
            Aucune création pour le moment — les artisans publient leurs démonstrations ici.
          </p>
        ) : null}
      </Reveal>

      {openIndex !== null && items[openIndex] ? (
        <ImmersiveGalleryModal
          items={items}
          initialIndex={openIndex}
          onClose={() => setOpenIndex(null)}
        />
      ) : null}
    </section>
  );
}

export function ArtisanFeedSkeleton() {
  return (
    <div className={cn("grid grid-cols-2 gap-3 sm:grid-cols-3 xl:grid-cols-4")}>
      {Array.from({ length: 8 }).map((_, i) => (
        <div key={i} className="aspect-[3/4] animate-pulse rounded-2xl bg-raised" />
      ))}
    </div>
  );
}
