import React, { useState, useEffect } from "react";
import { Link } from "@tanstack/react-router";
import { ImmersiveGalleryModal, MOCK_IMMERSIVE_ITEMS } from "./immersive-gallery";
import type { ImmersiveContent } from "@/lib/yonwa/types";
import { Eye, Heart, MessageCircle, Play, Image as ImageIcon, Loader2 } from "lucide-react";
import { loadArtisanContents, isSupabaseConfigured } from "@/lib/yonwa/supabase";

interface ArtisanMediaSectionProps {
  artisanId: string;
  artisanName: string;
  limit?: number;
}

export function ArtisanMediaSection({ artisanId, artisanName, limit = 6 }: ArtisanMediaSectionProps) {
  const [items, setItems] = useState<ImmersiveContent[]>([]);
  const [loading, setLoading] = useState(true);
  const [selectedGalleryIndex, setSelectedGalleryIndex] = useState<number | null>(null);

  useEffect(() => {
    if (!artisanId) {
      setLoading(false);
      return;
    }
    let cancelled = false;
    async function fetchMedia() {
      setLoading(true);
      try {
        if (isSupabaseConfigured()) {
          const data = await loadArtisanContents(artisanId, limit, 0);
          if (!cancelled) {
            // Strict: only show media from this artisan (backend already filters, double-check)
            setItems(data.filter(i => i.artisanId === artisanId));
          }
        } else {
          // Fallback to mock data filtered strictly by artisanId
          const filtered = MOCK_IMMERSIVE_ITEMS.filter(i => i.artisanId === artisanId).slice(0, limit);
          if (!cancelled) setItems(filtered);
        }
      } catch {
        if (!cancelled) {
          const filtered = MOCK_IMMERSIVE_ITEMS.filter(i => i.artisanId === artisanId).slice(0, limit);
          setItems(filtered);
        }
      } finally {
        if (!cancelled) setLoading(false);
      }
    }
    void fetchMedia();
    return () => { cancelled = true; };
  }, [artisanId, limit]);

  return (
    <div className="mt-8 rounded-3xl bg-surface p-6 shadow-[var(--shadow-border)]">
      <div className="flex flex-wrap items-center justify-between gap-3">
        <div>
          <h2 className="font-display text-xl font-bold">Contenu de l'Artisan (Séries 9:16)</h2>
          <p className="text-xs text-muted">Vidéos et démonstrations créées par {artisanName}</p>
        </div>

        {items.length > 0 && (
          <Link
            to="/series"
            search={{ artisanId }}
            className="text-xs font-semibold text-accent-blue hover:underline flex items-center gap-1"
          >
            Voir la galerie complète →
          </Link>
        )}
      </div>

      {loading ? (
        <div className="mt-8 flex items-center justify-center py-10">
          <Loader2 className="h-6 w-6 animate-spin text-amber-400" />
        </div>
      ) : items.length === 0 ? (
        <div className="mt-6 rounded-2xl bg-raised/50 p-6 text-center text-xs text-muted">
          <p className="text-sm font-medium mb-1">Aucun contenu publié</p>
          <p className="text-xs">Cet artisan n'a pas encore partagé de démonstration vidéo ou photo.</p>
        </div>
      ) : (
        /* 9:16 Cards Horizontal Scroll */
        <div className="mt-5 flex gap-4 overflow-x-auto pb-3 scrollbar-none">
          {items.map((item, index) => (
            <div
              key={item.id}
              onClick={() => setSelectedGalleryIndex(index)}
              className="group relative aspect-[9/16] w-36 flex-shrink-0 cursor-pointer overflow-hidden rounded-2xl bg-zinc-900 shadow-md transition-all hover:scale-105 hover:shadow-xl"
            >
              {item.mediaType === "video" ? (
                <video src={item.mediaUrl} className="h-full w-full object-cover" muted playsInline />
              ) : (
                <img src={item.mediaUrl} alt={item.title} className="h-full w-full object-cover" loading="lazy" />
              )}

              {/* Gradient */}
              <div className="absolute inset-0 bg-gradient-to-b from-black/40 via-transparent to-black/85" />

              {/* Top Right Duration / Badge */}
              <div className="absolute right-2 top-2 flex items-center gap-1 rounded-md bg-black/60 px-1.5 py-0.5 text-[10px] font-bold text-white backdrop-blur">
                {item.mediaType === "video" ? <Play className="h-3 w-3 fill-white" /> : <ImageIcon className="h-3 w-3" />}
                {item.durationSeconds
                  ? `${Math.floor(item.durationSeconds / 60)}:${(item.durationSeconds % 60).toString().padStart(2, "0")}`
                  : "9:16"}
              </div>

              {/* Bottom Metadata */}
              <div className="absolute inset-x-2 bottom-2 text-white">
                <p className="line-clamp-1 text-xs font-bold">{item.title}</p>
                <div className="mt-1 flex items-center justify-between text-[10px] text-white/80">
                  <span className="flex items-center gap-0.5">
                    <Eye className="h-3 w-3" /> {item.viewCount}
                  </span>
                  <span className="flex items-center gap-2">
                    <span className="flex items-center gap-0.5 text-red-400">
                      <Heart className="h-3 w-3 fill-red-400" /> {item.reactionCount}
                    </span>
                    <span className="flex items-center gap-0.5">
                      <MessageCircle className="h-3 w-3" /> {item.commentCount}
                    </span>
                  </span>
                </div>
              </div>
            </div>
          ))}
        </div>
      )}

      {/* Full Screen Viewer */}
      {selectedGalleryIndex !== null && (
        <ImmersiveGalleryModal
          initialIndex={selectedGalleryIndex}
          artisanId={artisanId}
          items={items}
          onClose={() => setSelectedGalleryIndex(null)}
        />
      )}
    </div>
  );
}
