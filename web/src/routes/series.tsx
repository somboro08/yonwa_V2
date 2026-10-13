import { createFileRoute, useNavigate } from "@tanstack/react-router";
import { z } from "zod";
import { ImmersiveGalleryModal, MOCK_IMMERSIVE_ITEMS } from "@/components/immersive-gallery";
import type { ImmersiveContent } from "@/lib/yonwa/types";
import { loadPublicImmersiveFeed, isSupabaseConfigured } from "@/lib/yonwa/supabase";
import { useState, useEffect } from "react";
import { Loader2, Film } from "lucide-react";

// Search params schema — artisanId is optional for filtering
const searchSchema = z.object({
  artisanId: z.string().optional(),
  startIndex: z.coerce.number().int().min(0).optional(),
});

export const Route = createFileRoute("/series")({
  head: () => ({
    meta: [
      { title: "Séries vidéo des artisans du Bénin | Yonwa" },
      {
        name: "description",
        content:
          "Découvrez en vidéo les gestes, les histoires et les savoir-faire des artisans et créateurs du Bénin.",
      },
      { property: "og:title", content: "Les artisans en vidéo | Yonwa" },
    ],
    links: [
      { rel: "canonical", href: "https://yonwa.korogone.site/series" },
    ],
  }),
  validateSearch: (s) => searchSchema.parse(s),
  component: SeriesPage,
});

function SeriesPage() {
  const navigate = useNavigate();
  const { artisanId, startIndex = 0 } = Route.useSearch();

  const [items, setItems] = useState<ImmersiveContent[]>([]);
  const [loading, setLoading] = useState(true);

  useEffect(() => {
    let cancelled = false;
    async function fetchFeed() {
      setLoading(true);
      try {
        if (isSupabaseConfigured()) {
          const data = await loadPublicImmersiveFeed(100, 0, artisanId);
          if (!cancelled) {
            setItems(data.length > 0 ? data : getFallback(artisanId));
          }
        } else {
          if (!cancelled) setItems(getFallback(artisanId));
        }
      } catch {
        if (!cancelled) setItems(getFallback(artisanId));
      } finally {
        if (!cancelled) setLoading(false);
      }
    }
    void fetchFeed();
    return () => { cancelled = true; };
  }, [artisanId]);

  if (loading) {
    return (
      <div className="min-h-screen bg-black flex items-center justify-center text-white">
        <div className="flex flex-col items-center gap-4">
          <Loader2 className="h-10 w-10 animate-spin text-amber-400" />
          <p className="text-sm text-white/60">Chargement des séries immersives…</p>
        </div>
      </div>
    );
  }

  if (items.length === 0) {
    return (
      <div className="min-h-screen bg-black flex items-center justify-center text-white">
        <div className="flex flex-col items-center gap-4 text-center px-6">
          <Film className="h-14 w-14 text-zinc-700" />
          <h2 className="text-lg font-bold">Aucun contenu disponible</h2>
          <p className="text-sm text-zinc-500 max-w-xs">
            {artisanId
              ? "Cet artisan n'a pas encore publié de contenu immersif."
              : "Aucun contenu immersif n'a été publié pour le moment."}
          </p>
          <button
            onClick={() => void navigate({ to: "/" })}
            className="mt-2 rounded-full bg-amber-400 px-6 py-2 text-sm font-bold text-black hover:bg-amber-300"
          >
            Retour à l'accueil
          </button>
        </div>
      </div>
    );
  }

  return (
    <div className="min-h-screen bg-black text-white">
      <ImmersiveGalleryModal
        initialIndex={startIndex}
        artisanId={artisanId}
        items={items}
        onClose={() => void navigate({ to: "/" })}
      />
    </div>
  );
}

function getFallback(artisanId?: string): ImmersiveContent[] {
  if (artisanId) {
    const filtered = MOCK_IMMERSIVE_ITEMS.filter(i => i.artisanId === artisanId);
    return filtered.length > 0 ? filtered : MOCK_IMMERSIVE_ITEMS;
  }
  return MOCK_IMMERSIVE_ITEMS;
}
