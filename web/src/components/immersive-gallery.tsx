import React, { useState, useEffect, useCallback, useRef } from "react";
import type { ImmersiveComment, ImmersiveContent } from "@/lib/yonwa/types";
import { toast } from "sonner";
import {
  Heart,
  MessageCircle,
  Bookmark,
  Download,
  Lock,
  X,
  Send,
  CornerDownRight,
  Loader2,
  ChevronUp,
  ChevronDown,
  Play,
  Volume2,
  VolumeX,
} from "lucide-react";
import {
  loadArtisanContents,
  loadImmersiveComments,
  createImmersiveComment,
  toggleImmersiveReaction,
  toggleImmersiveSave,
  isSupabaseConfigured,
} from "@/lib/yonwa/supabase";
import { useYonwa, type YonwaState } from "@/lib/yonwa/store";

// ─── Fallback mock data (used when Supabase is not configured) ───────────────
export const MOCK_IMMERSIVE_ITEMS: ImmersiveContent[] = [
  {
    id: "imm-1",
    artisanId: "guide-adjovi",
    artisanName: "Adjovi Kponou",
    title: "Secret de la Poterie Royale de Sè",
    description: "Découvrez le modelage traditionnel de l'argile rouge par la maître potière Adjovi.",
    mediaUrl: "https://assets.mixkit.co/videos/preview/mixkit-potter-shaping-clay-on-a-wheel-41551-large.mp4",
    mediaType: "video",
    durationSeconds: 75,
    allowDownload: true,
    viewCount: 3420,
    reactionCount: 245,
    commentCount: 18,
    savedCount: 89,
    createdAt: "2026-09-18T14:30:00Z",
  },
  {
    id: "imm-2",
    artisanId: "guide-foly",
    artisanName: "Foly Assogba",
    title: "Sculpture Sacrée d'Abomey",
    description: "Visite au cœur de l'atelier de bois précieux et motifs royaux d'Abomey.",
    mediaUrl: "https://images.unsplash.com/photo-1516450360452-9312f5e86fc7?auto=format&fit=crop&w=1200&q=80",
    mediaType: "image",
    allowDownload: false,
    viewCount: 1890,
    reactionCount: 182,
    commentCount: 12,
    savedCount: 45,
    createdAt: "2026-09-19T10:15:00Z",
  },
  {
    id: "imm-3",
    artisanId: "guide-toussaint",
    artisanName: "Toussaint Hounkpe",
    title: "Cité Lacustre de Ganvié au Crépuscule",
    description: "Une traversée féerique en pirogue sur les eaux calmes du lac Nokoué.",
    mediaUrl: "https://assets.mixkit.co/videos/preview/mixkit-boat-sailing-on-a-river-during-sunset-41484-large.mp4",
    mediaType: "video",
    durationSeconds: 55,
    allowDownload: true,
    viewCount: 5210,
    reactionCount: 512,
    commentCount: 45,
    savedCount: 210,
    createdAt: "2026-09-20T17:45:00Z",
  },
];

// ─── Props ───────────────────────────────────────────────────────────────────
interface ImmersiveGalleryModalProps {
  initialIndex?: number;
  artisanId?: string;
  items?: ImmersiveContent[]; // Optionally pass pre-loaded items
  onClose: () => void;
}

export function ImmersiveGalleryModal({
  initialIndex = 0,
  artisanId,
  items: propItems,
  onClose,
}: ImmersiveGalleryModalProps) {
  const user = useYonwa((s: YonwaState) => s.user);

  // ─── Items loading ─────────────────────────────────────────────────────────
  const [items, setItems] = useState<ImmersiveContent[]>(propItems ?? []);
  const [loading, setLoading] = useState(!propItems);

  useEffect(() => {
    if (propItems) {
      setItems(propItems);
      setLoading(false);
      return;
    }
    let cancelled = false;
    async function fetchItems() {
      setLoading(true);
      try {
        if (isSupabaseConfigured() && artisanId) {
          const data = await loadArtisanContents(artisanId, 50, 0);
          if (!cancelled) setItems(data.length > 0 ? data : MOCK_IMMERSIVE_ITEMS.filter(i => i.artisanId === artisanId));
        } else if (isSupabaseConfigured()) {
          // Load all public contents — fallback to mock
          setItems(MOCK_IMMERSIVE_ITEMS);
        } else {
          const filtered = artisanId
            ? MOCK_IMMERSIVE_ITEMS.filter(i => i.artisanId === artisanId)
            : MOCK_IMMERSIVE_ITEMS;
          if (!cancelled) setItems(filtered.length > 0 ? filtered : MOCK_IMMERSIVE_ITEMS);
        }
      } catch {
        if (!cancelled) setItems(MOCK_IMMERSIVE_ITEMS);
      } finally {
        if (!cancelled) setLoading(false);
      }
    }
    void fetchItems();
    return () => { cancelled = true; };
  }, [artisanId, propItems]);

  // ─── Navigation state ──────────────────────────────────────────────────────
  const [currentIndex, setCurrentIndex] = useState(0);
  useEffect(() => {
    if (items.length > 0) {
      setCurrentIndex(Math.min(initialIndex, items.length - 1));
    }
  }, [items, initialIndex]);

  // ─── Interactions state ────────────────────────────────────────────────────
  const [likeCountMap, setLikeCountMap] = useState<Record<string, number>>({});
  const [isLikedMap, setIsLikedMap] = useState<Record<string, boolean>>({});
  const [savedMap, setSavedMap] = useState<Record<string, boolean>>({});
  const [downloading, setDownloading] = useState(false);
  const [commentsOpen, setCommentsOpen] = useState(false);

  // ─── Comments state ────────────────────────────────────────────────────────
  const [commentsByItem, setCommentsByItem] = useState<Record<string, ImmersiveComment[]>>({});
  const [commentsLoading, setCommentsLoading] = useState(false);
  const [newCommentText, setNewCommentText] = useState("");
  const [replyingToId, setReplyingToId] = useState<string | null>(null);
  const [submittingComment, setSubmittingComment] = useState(false);

  // ─── Sound / playback ────────────────────────────────────────────────────
  // The videos used to be rendered `muted` with no controls, so nothing ever
  // had audio. They now start with sound on, plus an explicit toggle and a
  // tap-to-play fallback when the browser blocks autoplay-with-sound.
  const videoRef = useRef<HTMLVideoElement | null>(null);
  const [muted, setMuted] = useState(false);
  const [playing, setPlaying] = useState(true);

  useEffect(() => {
    const el = videoRef.current;
    if (!el) return;
    el.muted = muted;
    el.play()
      .then(() => setPlaying(true))
      .catch(() => setPlaying(false));
  }, [currentIndex, muted]);

  const currentItem = items[currentIndex];
  if (loading) {
    return (
      <div className="fixed inset-0 z-50 flex items-center justify-center bg-black text-white">
        <Loader2 className="h-10 w-10 animate-spin text-amber-400" />
      </div>
    );
  }
  if (!currentItem) return null;

  const currentLikes = likeCountMap[currentItem.id] ?? currentItem.reactionCount;
  const isLiked = isLikedMap[currentItem.id] ?? false;
  const isSaved = savedMap[currentItem.id] ?? false;
  const currentComments = commentsByItem[currentItem.id] ?? [];

  // ─── Load comments for current item ───────────────────────────────────────
  async function openComments() {
    setCommentsOpen(true);
    if (commentsByItem[currentItem.id]) return; // already loaded
    setCommentsLoading(true);
    try {
      if (isSupabaseConfigured()) {
        const data = await loadImmersiveComments(currentItem.id);
        setCommentsByItem(prev => ({ ...prev, [currentItem.id]: data }));
      } else {
        setCommentsByItem(prev => ({ ...prev, [currentItem.id]: [] }));
      }
    } catch {
      setCommentsByItem(prev => ({ ...prev, [currentItem.id]: [] }));
    } finally {
      setCommentsLoading(false);
    }
  }

  // ─── Toggle like ───────────────────────────────────────────────────────────
  async function handleToggleLike() {
    const wasLiked = isLikedMap[currentItem.id] ?? false;
    // Optimistic update
    setIsLikedMap(prev => ({ ...prev, [currentItem.id]: !wasLiked }));
    setLikeCountMap(prev => ({
      ...prev,
      [currentItem.id]: (prev[currentItem.id] ?? currentItem.reactionCount) + (wasLiked ? -1 : 1),
    }));

    if (isSupabaseConfigured() && user) {
      try {
        await toggleImmersiveReaction(currentItem.id, user.id);
      } catch {
        // Revert on error
        setIsLikedMap(prev => ({ ...prev, [currentItem.id]: wasLiked }));
        setLikeCountMap(prev => ({
          ...prev,
          [currentItem.id]: (prev[currentItem.id] ?? currentItem.reactionCount) + (wasLiked ? 1 : -1),
        }));
        toast.error("Erreur lors du like. Reconnectez-vous.");
      }
    } else if (!user) {
      toast.error("Connecte-toi pour liker ce contenu !");
    }
  }

  // ─── Toggle save ───────────────────────────────────────────────────────────
  async function handleToggleSave() {
    const wasSaved = savedMap[currentItem.id] ?? false;
    setSavedMap(prev => ({ ...prev, [currentItem.id]: !wasSaved }));
    if (!wasSaved) toast.success("Enregistré dans votre carnet de voyage !");

    if (isSupabaseConfigured() && user) {
      try {
        await toggleImmersiveSave(currentItem.id, user.id);
      } catch {
        setSavedMap(prev => ({ ...prev, [currentItem.id]: wasSaved }));
        toast.error("Erreur lors de l'enregistrement.");
      }
    } else if (!user) {
      toast.error("Connecte-toi pour sauvegarder ce contenu !");
    }
  }

  // ─── Download ──────────────────────────────────────────────────────────────
  function handleDownload() {
    if (!currentItem.allowDownload) {
      toast.error(`L'artisan (${currentItem.artisanName}) n'a pas autorisé le téléchargement de ce contenu.`);
      return;
    }
    setDownloading(true);
    const a = document.createElement("a");
    a.href = currentItem.mediaUrl;
    a.download = `${currentItem.title}.${currentItem.mediaType === "video" ? "mp4" : "jpg"}`;
    a.target = "_blank";
    document.body.appendChild(a);
    a.click();
    document.body.removeChild(a);
    toast.success("Téléchargement démarré !");
    setTimeout(() => setDownloading(false), 2000);
  }

  // ─── Add comment ───────────────────────────────────────────────────────────
  async function handleAddComment(e: React.FormEvent) {
    e.preventDefault();
    if (!newCommentText.trim()) return;
    if (!user) {
      toast.error("Connecte-toi pour commenter !");
      return;
    }
    setSubmittingComment(true);
    try {
      if (isSupabaseConfigured()) {
        const newComment = await createImmersiveComment(
          currentItem.id,
          user.id,
          newCommentText.trim(),
          replyingToId ?? undefined,
        );
        setCommentsByItem(prev => ({
          ...prev,
          [currentItem.id]: [...(prev[currentItem.id] ?? []), newComment],
        }));
      } else {
        const localComment: ImmersiveComment = {
          id: `c_${Date.now()}`,
          contentId: currentItem.id,
          userId: user.id,
          author: user.displayName,
          body: newCommentText.trim(),
          parentId: replyingToId ?? undefined,
          likeCount: 0,
          createdAt: new Date().toISOString(),
        };
        setCommentsByItem(prev => ({
          ...prev,
          [currentItem.id]: [...(prev[currentItem.id] ?? []), localComment],
        }));
      }
      setNewCommentText("");
      setReplyingToId(null);
      toast.success("Commentaire publié !");
    } catch (err: any) {
      toast.error(err.message || "Erreur lors de la publication du commentaire.");
    } finally {
      setSubmittingComment(false);
    }
  }

  // ─── Navigation ────────────────────────────────────────────────────────────
  function goNext() {
    setCurrentIndex(i => Math.min(i + 1, items.length - 1));
    setCommentsOpen(false);
  }
  function goPrev() {
    setCurrentIndex(i => Math.max(i - 1, 0));
    setCommentsOpen(false);
  }

  // ─── Keyboard navigation ───────────────────────────────────────────────────
  useEffect(() => {
    function onKey(e: KeyboardEvent) {
      if (e.key === "Escape") onClose();
      if (e.key === "ArrowDown") goNext();
      if (e.key === "ArrowUp") goPrev();
    }
    window.addEventListener("keydown", onKey);
    return () => window.removeEventListener("keydown", onKey);
  }, [items.length]);

  return (
    <div className="fixed inset-0 z-50 flex items-center justify-center bg-black/95 text-white backdrop-blur-md">
      {/* Top Header */}
      <div className="absolute left-4 top-4 z-20 flex items-center gap-3">
        <button
          onClick={onClose}
          className="flex h-10 w-10 items-center justify-center rounded-full bg-black/60 backdrop-blur transition hover:bg-black/80"
        >
          <X className="h-5 w-5" />
        </button>
        <div className="max-w-xs">
          <h2 className="font-display text-base font-bold leading-tight line-clamp-1">{currentItem.title}</h2>
          <p className="text-xs text-white/70">Série Immersive • {currentItem.artisanName}</p>
        </div>
      </div>

      {/* Item counter top-right */}
      <div className="absolute right-4 top-4 z-20 rounded-full bg-black/60 px-3 py-1 text-xs font-bold backdrop-blur">
        {currentIndex + 1} / {items.length}
      </div>

      {/* Main Viewport */}
      <div className="relative flex h-full w-full max-w-lg items-center justify-center">
        {currentItem.mediaType === "video" ? (
          <video
            key={currentItem.id}
            ref={videoRef}
            src={currentItem.mediaUrl}
            autoPlay
            loop
            playsInline
            muted={muted}
            onPlay={() => setPlaying(true)}
            onPause={() => setPlaying(false)}
            onClick={() => {
              const el = videoRef.current;
              if (!el) return;
              if (el.paused) void el.play().catch(() => setPlaying(false));
              else el.pause();
            }}
            className="h-full w-full cursor-pointer object-cover"
          />
        ) : (
          <img
            key={currentItem.id}
            src={currentItem.mediaUrl}
            alt={currentItem.title}
            className="h-full w-full object-cover"
          />
        )}

        {/* Gradient overlays */}
        <div className="absolute inset-0 pointer-events-none bg-gradient-to-b from-black/50 via-transparent to-black/80" />

        {/* Tap-to-play fallback when autoplay with sound is blocked */}
        {!playing && currentItem.mediaType === "video" ? (
          <button
            type="button"
            onClick={() => void videoRef.current?.play().catch(() => setPlaying(false))}
            className="absolute inset-0 z-10 flex items-center justify-center"
            aria-label="Lire la vidéo"
          >
            <span className="flex h-16 w-16 items-center justify-center rounded-full bg-black/55 backdrop-blur transition hover:bg-black/70">
              <Play className="ml-1 h-7 w-7 fill-white text-white" />
            </span>
          </button>
        ) : null}

        {/* Side Actions (TikTok / Reels format) */}
        <div className="absolute right-4 bottom-28 z-20 flex flex-col items-center gap-5">
          {/* Sound */}
          {currentItem.mediaType === "video" ? (
            <button
              onClick={() => setMuted((m) => !m)}
              className="group flex flex-col items-center gap-1 focus:outline-none"
              aria-label={muted ? "Activer le son" : "Couper le son"}
            >
              <div className="flex h-12 w-12 items-center justify-center rounded-full border border-white/20 bg-black/40 text-white backdrop-blur transition group-hover:scale-110">
                {muted ? <VolumeX className="h-6 w-6" /> : <Volume2 className="h-6 w-6" />}
              </div>
              <span className="text-xs font-bold">{muted ? "Son coupé" : "Son actif"}</span>
            </button>
          ) : null}

          {/* Like */}
          <button
            onClick={handleToggleLike}
            className="group flex flex-col items-center gap-1 focus:outline-none"
          >
            <div className={`flex h-12 w-12 items-center justify-center rounded-full border border-white/20 bg-black/40 backdrop-blur transition-all group-hover:scale-110 ${isLiked ? "bg-red-500/20 border-red-500/50" : ""}`}>
              <Heart className={`h-6 w-6 transition-all ${isLiked ? "fill-red-500 text-red-500 scale-110" : "text-white"}`} />
            </div>
            <span className="text-xs font-bold">{currentLikes}</span>
          </button>

          {/* Comment */}
          <button
            onClick={openComments}
            className="group flex flex-col items-center gap-1 focus:outline-none"
          >
            <div className="flex h-12 w-12 items-center justify-center rounded-full border border-white/20 bg-black/40 text-white backdrop-blur transition group-hover:scale-110">
              <MessageCircle className="h-6 w-6" />
            </div>
            <span className="text-xs font-bold">{currentComments.length || currentItem.commentCount}</span>
          </button>

          {/* Save */}
          <button
            onClick={handleToggleSave}
            className="group flex flex-col items-center gap-1 focus:outline-none"
          >
            <div className={`flex h-12 w-12 items-center justify-center rounded-full border border-white/20 bg-black/40 backdrop-blur transition group-hover:scale-110 ${isSaved ? "bg-amber-500/20 border-amber-500/50" : ""}`}>
              <Bookmark className={`h-6 w-6 transition-all ${isSaved ? "fill-amber-400 text-amber-400" : "text-white"}`} />
            </div>
            <span className="text-xs font-bold">{isSaved ? "Sauvé" : "Sauver"}</span>
          </button>

          {/* Download */}
          <button
            onClick={handleDownload}
            disabled={downloading}
            className="group flex flex-col items-center gap-1 focus:outline-none"
          >
            <div className={`flex h-12 w-12 items-center justify-center rounded-full border border-white/20 bg-black/40 backdrop-blur transition group-hover:scale-110 ${currentItem.allowDownload ? "text-amber-400" : "opacity-50"}`}>
              {currentItem.allowDownload ? <Download className="h-6 w-6" /> : <Lock className="h-6 w-6 text-white/50" />}
            </div>
            <span className="text-[10px] font-semibold">{currentItem.allowDownload ? "Télécharger" : "Protégé"}</span>
          </button>
        </div>

        {/* Up/Down Navigation buttons */}
        <div className="absolute right-4 top-1/2 -translate-y-1/2 z-20 flex flex-col gap-2">
          <button
            onClick={goPrev}
            disabled={currentIndex === 0}
            className="flex h-10 w-10 items-center justify-center rounded-full bg-black/60 text-white backdrop-blur disabled:opacity-30 hover:bg-black/80 transition"
          >
            <ChevronUp className="h-5 w-5" />
          </button>
          <button
            onClick={goNext}
            disabled={currentIndex === items.length - 1}
            className="flex h-10 w-10 items-center justify-center rounded-full bg-black/60 text-white backdrop-blur disabled:opacity-30 hover:bg-black/80 transition"
          >
            <ChevronDown className="h-5 w-5" />
          </button>
        </div>

        {/* Bottom Info Bar */}
        <div className="absolute left-4 bottom-6 z-20 max-w-[75%]">
          <div className="flex items-center gap-2">
            <span className="font-bold text-sm">{currentItem.artisanName}</span>
            <span className="rounded-full bg-amber-400/20 px-2 py-0.5 text-[10px] font-bold text-amber-400 border border-amber-400/30">
              Artisan Certifié
            </span>
          </div>
          <p className="mt-1 text-xs leading-snug text-white/90 line-clamp-2">{currentItem.description}</p>
          <div className="mt-1.5 flex items-center gap-3 text-[11px] text-white/60">
            <span>👀 {currentItem.viewCount} vues</span>
            <span>•</span>
            <span className={currentItem.allowDownload ? "text-emerald-400" : "text-amber-400"}>
              {currentItem.allowDownload ? "📥 Téléchargeable" : "🔒 Protégé"}
            </span>
          </div>
        </div>
      </div>

      {/* Side Comment Panel */}
      {commentsOpen && (
        <div className="absolute right-0 top-0 bottom-0 z-30 flex w-full max-w-sm flex-col bg-zinc-900/95 p-5 shadow-2xl backdrop-blur-md border-l border-zinc-800">
          <div className="flex items-center justify-between border-b border-zinc-800 pb-4">
            <h3 className="font-display text-base font-bold">
              Commentaires {commentsLoading ? "" : `(${currentComments.length})`}
            </h3>
            <button onClick={() => setCommentsOpen(false)} className="rounded-full p-1.5 hover:bg-zinc-800 transition">
              <X className="h-4 w-4" />
            </button>
          </div>

          <div className="flex-1 overflow-y-auto py-4 space-y-4">
            {commentsLoading ? (
              <div className="flex items-center justify-center py-10">
                <Loader2 className="h-6 w-6 animate-spin text-amber-400" />
              </div>
            ) : currentComments.length === 0 ? (
              <p className="py-8 text-center text-xs text-zinc-400">Soyez le premier à commenter cette série !</p>
            ) : (
              currentComments
                .filter(c => !c.parentId)
                .map(parent => {
                  const replies = currentComments.filter(r => r.parentId === parent.id);
                  return (
                    <div key={parent.id} className="space-y-2">
                      <div className="rounded-2xl bg-zinc-800/60 p-3">
                        <div className="flex items-center justify-between">
                          <span className="text-xs font-bold text-amber-400">{parent.author}</span>
                          <span className="text-[10px] text-zinc-500">
                            {new Date(parent.createdAt).toLocaleDateString("fr-FR", { day: "numeric", month: "short" })}
                          </span>
                        </div>
                        <p className="mt-1 text-xs text-zinc-200">{parent.body}</p>
                        <div className="mt-2 flex items-center gap-3 text-[11px] text-zinc-400">
                          <span className="flex items-center gap-1">
                            <Heart className="h-3 w-3 text-red-400" /> {parent.likeCount}
                          </span>
                          <button
                            onClick={() => setReplyingToId(parent.id)}
                            className="flex items-center gap-1 hover:text-white transition"
                          >
                            <CornerDownRight className="h-3 w-3" /> Répondre
                          </button>
                        </div>
                      </div>

                      {/* Nested replies */}
                      {replies.map(reply => (
                        <div key={reply.id} className="ml-5 rounded-xl bg-zinc-800/40 p-2.5 border-l-2 border-amber-400/50">
                          <span className="text-[11px] font-bold text-white">{reply.author}</span>
                          <p className="mt-0.5 text-[11px] text-zinc-300">{reply.body}</p>
                        </div>
                      ))}
                    </div>
                  );
                })
            )}
          </div>

          {/* Comment input form */}
          <form onSubmit={handleAddComment} className="border-t border-zinc-800 pt-3">
            {replyingToId && (
              <div className="mb-2 flex items-center justify-between rounded-lg bg-amber-400/10 px-3 py-1.5 text-xs text-amber-400">
                <span>Réponse en cours...</span>
                <button type="button" onClick={() => setReplyingToId(null)} className="underline hover:text-amber-300">
                  Annuler
                </button>
              </div>
            )}
            <div className="flex gap-2">
              <input
                type="text"
                value={newCommentText}
                onChange={e => setNewCommentText(e.target.value)}
                placeholder={replyingToId ? "Écrire une réponse..." : "Ajouter un commentaire..."}
                className="flex-1 rounded-full bg-zinc-800 px-4 py-2 text-xs text-white placeholder-zinc-500 outline-none focus:ring-1 focus:ring-amber-400"
              />
              <button
                type="submit"
                disabled={submittingComment || !newCommentText.trim()}
                className="flex h-9 w-9 items-center justify-center rounded-full bg-amber-400 text-black hover:bg-amber-300 disabled:opacity-50 transition"
              >
                {submittingComment ? <Loader2 className="h-4 w-4 animate-spin" /> : <Send className="h-4 w-4" />}
              </button>
            </div>
          </form>
        </div>
      )}
    </div>
  );
}
