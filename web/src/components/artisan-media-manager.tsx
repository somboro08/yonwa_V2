import React, { useEffect, useState } from "react";
import type { ImmersiveContent } from "@/lib/yonwa/types";
import { MOCK_IMMERSIVE_ITEMS } from "./immersive-gallery";
import { toast } from "sonner";
import {
  Plus,
  Edit2,
  Trash2,
  Eye,
  Heart,
  Film,
  Image as ImageIcon,
  X,
  Upload,
  Link as LinkIcon,
  Check,
  Star,
  MapPin,
  Tag,
  Clock,
} from "lucide-react";
import { uploadImmersiveMedia, createImmersiveContent, updateImmersiveContent, deleteImmersiveContent, loadArtisanContents, isSupabaseConfigured } from "@/lib/yonwa/supabase";

interface ArtisanMediaManagerProps {
  artisanId: string;
  artisanName: string;
}

const BENIN_CITIES = ["Cotonou", "Ouidah", "Abomey", "Porto-Novo", "Natitingou", "Parakou", "Grand-Popo"];
const CONTENT_CATEGORIES = ["Poterie", "Tissage", "Sculpture", "Cuisine", "Bronze", "Musique", "Perles", "Cuir"];

/** "1:23" / "0:45" / "90" → seconds. Returns null when unreadable. */
function parseDuration(value: string): number | null {
  const parts = value
    .trim()
    .split(":")
    .map((part) => Number(part.replace(",", ".").trim()));
  if (!parts.length || parts.some((part) => Number.isNaN(part) || part < 0)) return null;
  const total = parts.reduce((acc, part) => acc * 60 + part, 0);
  return total > 0 ? Math.round(total) : null;
}

/** PostgREST/storage messages are English and often empty — speak to the artisan. */
function humanizePublishError(error: unknown): string {
  const raw = String((error as { message?: string } | null)?.message ?? error ?? "").trim();
  const lower = raw.toLowerCase();
  if (!raw) return "Publication impossible : le serveur a répondu sans détails. Réessaie dans un instant.";
  if (lower.includes("row-level security") || lower.includes("violates policy")) {
    return "Tu ne peux publier que sur ton propre profil. Reconnecte-toi, puis réessaie depuis ton profil.";
  }
  if (lower.includes("duplicate key")) return "Ce contenu a déjà été publié.";
  if (lower.includes("failed to fetch") || lower.includes("network")) {
    return "Connexion perdue pendant la publication. Vérifie le réseau et réessaie.";
  }
  return raw;
}

export function ArtisanMediaManager({ artisanId, artisanName }: ArtisanMediaManagerProps) {
  // Seeded from the backend: without it a published item looked like it
  // disappeared as soon as the page was reloaded.
  const [items, setItems] = useState<ImmersiveContent[]>([]);
  const [listLoading, setListLoading] = useState(true);

  useEffect(() => {
    let cancelled = false;
    async function load() {
      if (!isSupabaseConfigured()) {
        setItems(MOCK_IMMERSIVE_ITEMS.filter((i) => i.artisanId === artisanId || !artisanId));
        setListLoading(false);
        return;
      }
      try {
        const data = await loadArtisanContents(artisanId, 50, 0);
        if (!cancelled) setItems(data);
      } catch {
        if (!cancelled) setItems([]);
      } finally {
        if (!cancelled) setListLoading(false);
      }
    }
    void load();
    return () => {
      cancelled = true;
    };
  }, [artisanId]);

  const [dialogOpen, setDialogOpen] = useState(false);
  const [editingItem, setEditingItem] = useState<ImmersiveContent | null>(null);

  // Form states
  const [title, setTitle] = useState("");
  const [description, setDescription] = useState("");
  const [mediaType, setMediaType] = useState<"video" | "image">("video");
  const [inputMode, setInputMode] = useState<"file" | "url">("file");

  // Single or multiple media files
  const [selectedFile, setSelectedFile] = useState<File | null>(null);
  const [selectedImages, setSelectedImages] = useState<{ file?: File; url: string; isCover: boolean }[]>([]);
  const [mediaUrl, setMediaUrl] = useState("");
  const [previewUrl, setPreviewUrl] = useState("");

  // Duration, City & Category
  const [duration, setDuration] = useState("0:45");
  const [selectedCity, setSelectedCity] = useState("Cotonou");
  const [customCity, setCustomCity] = useState("");
  const [selectedCategory, setSelectedCategory] = useState("Artisanat");
  const [customCategory, setCustomCategory] = useState("");

  const [allowDownload, setAllowDownload] = useState(true);
  const [isUploading, setIsUploading] = useState(false);

  function openCreate() {
    setEditingItem(null);
    setTitle("");
    setDescription("");
    setMediaType("video");
    setInputMode("file");
    setSelectedFile(null);
    setSelectedImages([]);
    setMediaUrl("");
    setPreviewUrl("");
    setDuration("0:45");
    setSelectedCity("Cotonou");
    setCustomCity("");
    setSelectedCategory("Artisanat");
    setCustomCategory("");
    setAllowDownload(true);
    setDialogOpen(true);
  }

  function openEdit(item: ImmersiveContent) {
    setEditingItem(item);
    setTitle(item.title);
    setDescription(item.description ?? "");
    setMediaType(item.mediaType);
    setInputMode("url");
    setSelectedFile(null);
    setSelectedImages([{ url: item.mediaUrl, isCover: true }]);
    setMediaUrl(item.mediaUrl);
    setPreviewUrl(item.mediaUrl);
    setDuration(item.durationSeconds ? `${Math.floor(item.durationSeconds / 60)}:${(item.durationSeconds % 60).toString().padStart(2, "0")}` : "0:45");
    setAllowDownload(item.allowDownload);
    setDialogOpen(true);
  }

  function handleFileSelect(e: React.ChangeEvent<HTMLInputElement>) {
    const files = e.target.files;
    // Allow picking the same file again after removing it.
    const picked = files ? Array.from(files) : [];
    e.target.value = "";
    if (picked.length === 0) return;

    if (mediaType === "video") {
      const file = picked[0];
      setSelectedFile(file);
      const url = URL.createObjectURL(file);
      setPreviewUrl(url);
      setMediaUrl(url);
    } else {
      // Photo / Multiple images support
      const newImages = picked.map((f, index) => ({
        file: f,
        url: URL.createObjectURL(f),
        isCover: selectedImages.length === 0 && index === 0,
      }));
      const updated = [...selectedImages, ...newImages];
      setSelectedImages(updated);
      const cover = updated.find((img) => img.isCover) ?? updated[0];
      if (cover) {
        setPreviewUrl(cover.url);
        setMediaUrl(cover.url);
      }
    }
  }

  function setCoverImage(index: number) {
    const updated = selectedImages.map((img, i) => ({
      ...img,
      isCover: i === index,
    }));
    setSelectedImages(updated);
    setPreviewUrl(updated[index].url);
    setMediaUrl(updated[index].url);
    toast.success("Image de couverture définie !");
  }

  function removeImage(index: number) {
    const updated = selectedImages.filter((_, i) => i !== index);
    if (updated.length > 0 && !updated.some((img) => img.isCover)) {
      updated[0].isCover = true;
    }
    setSelectedImages(updated);
    if (updated.length > 0) {
      setPreviewUrl(updated[0].url);
      setMediaUrl(updated[0].url);
    } else {
      setPreviewUrl("");
      setMediaUrl("");
    }
  }

  async function handleDelete(id: string) {
    if (confirm("Voulez-vous vraiment supprimer ce contenu ?")) {
      try {
        if (isSupabaseConfigured()) {
          await deleteImmersiveContent(id);
        }
        setItems((prev) => prev.filter((i) => i.id !== id));
        toast.success("Contenu supprimé avec succès.");
      } catch (err) {
        toast.error(`Suppression impossible : ${humanizePublishError(err)}`);
      }
    }
  }

  async function handleSubmit(e: React.FormEvent) {
    e.preventDefault();
    if (!title.trim()) {
      toast.error("Veuillez renseigner le titre du contenu.");
      return;
    }

    const finalUrl = previewUrl || mediaUrl;
    if (!finalUrl && !selectedFile && selectedImages.length === 0) {
      toast.error("Veuillez sélectionner ou télécharger une vidéo ou photo.");
      return;
    }

    const finalCity = selectedCity === "Autre" ? customCity.trim() || "Cotonou" : selectedCity;
    const finalCategory = selectedCategory === "Autre" ? customCategory.trim() || "Artisanat" : selectedCategory;

    setIsUploading(true);

    try {
      let uploadedUrl = finalUrl;
      const durationSeconds = parseDuration(duration);

      // Supabase upload if file provided
      if (isSupabaseConfigured() && (selectedFile || selectedImages.some((img) => img.file))) {
        if (mediaType === "video" && selectedFile) {
          const res = await uploadImmersiveMedia(selectedFile, artisanId);
          uploadedUrl = res.url;
        } else if (selectedImages.length > 0) {
          const coverItem = selectedImages.find((i) => i.isCover) ?? selectedImages[0];
          if (coverItem.file) {
            const res = await uploadImmersiveMedia(coverItem.file, artisanId);
            uploadedUrl = res.url;
          }
        }
      }

      if (editingItem) {
        const mediaChanged = Boolean(uploadedUrl) && (uploadedUrl !== editingItem.mediaUrl || mediaType !== editingItem.mediaType);
        if (isSupabaseConfigured()) {
          await updateImmersiveContent(editingItem.id, {
            title,
            description,
            allowDownload,
            durationSeconds: durationSeconds ?? undefined,
            ...(mediaChanged ? { mediaUrl: uploadedUrl, mediaType } : {}),
          });
        }
        setItems((prev) =>
          prev.map((i) =>
            i.id === editingItem.id
              ? {
                  ...i,
                  title,
                  description,
                  mediaType,
                  mediaUrl: uploadedUrl || i.mediaUrl,
                  allowDownload,
                  durationSeconds: durationSeconds ?? i.durationSeconds,
                }
              : i,
          ),
        );
        toast.success("Contenu mis à jour avec succès !");
      } else {
        if (isSupabaseConfigured()) {
          // Errors must surface: swallowing them made a failed publication
          // look like a success while nothing was stored.
          const created = await createImmersiveContent({
            artisanId,
            title,
            description,
            mediaUrl: uploadedUrl,
            mediaType,
            allowDownload,
            durationSeconds: durationSeconds ?? undefined,
          });
          setItems((prev) => [created, ...prev]);
        } else {
          const localItem: ImmersiveContent = {
            id: `imm_${Date.now()}`,
            artisanId,
            artisanName,
            title,
            description,
            mediaType,
            mediaUrl: uploadedUrl || "https://images.unsplash.com/photo-1513519245088-0e12902e5a38?auto=format&fit=crop&w=800&q=80",
            allowDownload,
            durationSeconds: durationSeconds ?? undefined,
            viewCount: 1,
            reactionCount: 0,
            commentCount: 0,
            savedCount: 0,
            createdAt: new Date().toISOString(),
          };
          setItems((prev) => [localItem, ...prev]);
        }
        toast.success("Nouveau contenu publié avec succès !");
      }

      setDialogOpen(false);
    } catch (error) {
      toast.error(humanizePublishError(error));
    } finally {
      setIsUploading(false);
    }
  }

  return (
    <div className="rounded-3xl bg-surface p-4 shadow-[var(--shadow-border)] sm:p-5">
      <div className="flex items-center justify-between">
        <div>
          <h2 className="font-display text-lg font-bold sm:text-xl">Mes contenus</h2>
          <p className="text-xs text-muted">Vidéos et photos publiées</p>
        </div>
        <button
          onClick={openCreate}
          className="flex shrink-0 items-center gap-2 rounded-2xl bg-amber-400 px-3 py-2.5 text-xs font-bold text-black shadow-md transition-all hover:bg-amber-300 sm:px-4"
        >
          <Plus className="h-4 w-4" /> Publier
        </button>
      </div>

      <div className="-mx-1 mt-5 flex snap-x snap-mandatory gap-3 overflow-x-auto px-1 pb-3 [scrollbar-width:thin]">
        {listLoading ? (
          <p className="py-4 text-xs text-muted">Chargement de tes contenus…</p>
        ) : items.length === 0 ? (
          <div className="w-full rounded-2xl border border-dashed border-border bg-raised/40 p-5 text-center">
            <p className="text-sm font-semibold">Aucun contenu publié pour l'instant</p>
            <p className="mt-1 text-xs text-muted">Publie ta première vidéo ou photo pour la retrouver ici.</p>
          </div>
        ) : null}
        {items.map((item) => (
          <div key={item.id} className="relative flex h-36 w-[min(78vw,280px)] shrink-0 snap-start gap-3 rounded-2xl border border-border bg-raised p-2.5 transition-colors hover:border-amber-400/50 sm:w-[280px]">
            <div className="relative h-full w-[68px] shrink-0 overflow-hidden rounded-xl bg-black">
              {item.mediaType === "video" ? (
                <video src={item.mediaUrl} preload="metadata" className="h-full w-full object-cover" muted playsInline />
              ) : (
                <img src={item.mediaUrl} alt={item.title} className="h-full w-full object-cover" />
              )}
              <div className="absolute top-1 left-1 rounded-full bg-black/60 p-1 text-white backdrop-blur-sm">
                {item.mediaType === "video" ? <Film className="h-3 w-3" /> : <ImageIcon className="h-3 w-3" />}
              </div>
            </div>

            <div className="flex min-w-0 flex-1 flex-col justify-between py-0.5">
              <div className="min-w-0">
                <h3 className="line-clamp-2 text-sm font-bold leading-snug">{item.title}</h3>
                <p className="mt-1 text-[11px] text-muted">{item.mediaType === "video" ? "Vidéo" : "Photo"}</p>
              </div>

              <div className="flex items-center justify-between gap-1 border-t border-border/50 pt-1.5 text-[10px] text-muted">
                <div className="flex min-w-0 items-center gap-2">
                  <span className="inline-flex items-center gap-1"><Eye className="h-3 w-3" /> {item.viewCount}</span>
                  <span className="inline-flex items-center gap-1"><Heart className="h-3 w-3 text-red-400" /> {item.reactionCount}</span>
                </div>

                <div className="flex items-center gap-1">
                  <button type="button" aria-label={`Modifier ${item.title}`} onClick={() => openEdit(item)} className="rounded-lg p-1.5 text-accent-blue transition-colors hover:bg-surface">
                    <Edit2 className="h-3.5 w-3.5" />
                  </button>
                  <button type="button" aria-label={`Supprimer ${item.title}`} onClick={() => handleDelete(item.id)} className="rounded-lg p-1.5 text-red-500 transition-colors hover:bg-surface">
                    <Trash2 className="h-3.5 w-3.5" />
                  </button>
                </div>
              </div>
            </div>
          </div>
        ))}
      </div>

      {/* Dialog Modal */}
      {dialogOpen && (
        <div className="fixed inset-0 z-50 flex items-center justify-center bg-black/70 p-4 backdrop-blur-md">
          <div className="max-h-[90vh] w-full max-w-xl overflow-y-auto rounded-3xl bg-surface p-6 shadow-2xl border border-border">
            <div className="flex items-center justify-between border-b border-border pb-4">
              <h3 className="font-display text-lg font-bold">
                {editingItem ? "Modifier le contenu" : "Publier un nouveau contenu média"}
              </h3>
              <button onClick={() => setDialogOpen(false)} className="rounded-full p-1.5 hover:bg-raised transition-colors">
                <X className="h-5 w-5" />
              </button>
            </div>

            <form onSubmit={handleSubmit} className="mt-4 space-y-4">
              {/* Type Switcher (Video vs Photo) */}
              <div>
                <label className="text-xs font-semibold text-muted mb-1.5 block">Format du contenu</label>
                <div className="grid grid-cols-2 gap-3">
                  <button
                    type="button"
                    onClick={() => {
                      setMediaType("video");
                      setSelectedImages([]);
                    }}
                    className={`flex items-center justify-center gap-2 rounded-2xl p-3 text-xs font-bold border transition-all ${
                      mediaType === "video"
                        ? "bg-amber-400/10 border-amber-400 text-amber-500 shadow-sm"
                        : "bg-raised border-border text-muted hover:border-muted"
                    }`}
                  >
                    <Film className="h-4 w-4" /> Vidéo Immersive (9:16)
                  </button>
                  <button
                    type="button"
                    onClick={() => {
                      setMediaType("image");
                      setSelectedFile(null);
                    }}
                    className={`flex items-center justify-center gap-2 rounded-2xl p-3 text-xs font-bold border transition-all ${
                      mediaType === "image"
                        ? "bg-amber-400/10 border-amber-400 text-amber-500 shadow-sm"
                        : "bg-raised border-border text-muted hover:border-muted"
                    }`}
                  >
                    <ImageIcon className="h-4 w-4" /> Galerie / Photos (9:16)
                  </button>
                </div>
              </div>

              {/* Media Upload Options (File Upload vs URL) */}
              <div className="rounded-2xl border border-border bg-raised/50 p-4 space-y-3">
                <div className="flex items-center justify-between">
                  <span className="text-xs font-semibold">Média & Fichiers</span>
                  <div className="flex items-center gap-2 text-xs">
                    <button
                      type="button"
                      onClick={() => setInputMode("file")}
                      className={`flex items-center gap-1 rounded-lg px-2.5 py-1 transition-all ${
                        inputMode === "file" ? "bg-amber-400 text-black font-bold" : "text-muted hover:bg-raised"
                      }`}
                    >
                      <Upload className="h-3 w-3" /> Fichier local
                    </button>
                    <button
                      type="button"
                      onClick={() => setInputMode("url")}
                      className={`flex items-center gap-1 rounded-lg px-2.5 py-1 transition-all ${
                        inputMode === "url" ? "bg-amber-400 text-black font-bold" : "text-muted hover:bg-raised"
                      }`}
                    >
                      <LinkIcon className="h-3 w-3" /> Lien URL
                    </button>
                  </div>
                </div>

                {inputMode === "file" ? (
                  <div>
                    <label className="flex flex-col items-center justify-center rounded-2xl border-2 border-dashed border-border p-6 hover:border-amber-400/50 bg-raised cursor-pointer transition-colors text-center">
                      <Upload className="h-8 w-8 text-amber-500 mb-2" />
                      <span className="text-xs font-bold">
                        {mediaType === "video" ? "Sélectionner une vidéo" : "Sélectionner une ou plusieurs photos"}
                      </span>
                      <span className="text-[11px] text-muted mt-1">Format recommandé 9:16 vertical</span>
                      <input
                        type="file"
                        accept={mediaType === "video" ? "video/*" : "image/*"}
                        multiple={mediaType === "image"}
                        onChange={handleFileSelect}
                        className="hidden"
                      />
                    </label>
                  </div>
                ) : (
                  <div>
                    <input
                      type="url"
                      value={mediaUrl}
                      onChange={(e) => {
                        setMediaUrl(e.target.value);
                        setPreviewUrl(e.target.value);
                      }}
                      placeholder={mediaType === "video" ? "https://exemple.com/video.mp4" : "https://exemple.com/photo.jpg"}
                      className="w-full rounded-2xl bg-raised px-4 py-2.5 text-xs outline-none border border-border"
                    />
                  </div>
                )}

                {/* Photo Gallery items & cover selector */}
                {mediaType === "image" && selectedImages.length > 0 && (
                  <div className="space-y-2 pt-2 border-t border-border">
                    <span className="text-[11px] font-semibold text-muted block">Photos sélectionnées (cliquez pour choisir la couverture)</span>
                    <div className="flex gap-2 overflow-x-auto pb-2 scrollbar-none">
                      {selectedImages.map((img, i) => (
                        <div key={i} className="relative aspect-[9/16] w-16 flex-shrink-0 rounded-xl overflow-hidden bg-black border-2 border-transparent group">
                          <img src={img.url} className="h-full w-full object-cover" />
                          {img.isCover && (
                            <div className="absolute top-1 left-1 rounded bg-amber-400 px-1 py-0.5 text-[9px] font-bold text-black flex items-center gap-0.5">
                              <Star className="h-2.5 w-2.5 fill-black" /> Couverture
                            </div>
                          )}
                          <div className="absolute inset-0 bg-black/40 opacity-0 group-hover:opacity-100 flex flex-col justify-between p-1 transition-opacity">
                            <button
                              type="button"
                              onClick={() => removeImage(i)}
                              className="self-end rounded-full bg-red-500 p-0.5 text-white"
                            >
                              <X className="h-3 w-3" />
                            </button>
                            {!img.isCover && (
                              <button
                                type="button"
                                onClick={() => setCoverImage(i)}
                                className="w-full rounded bg-amber-400 py-0.5 text-[9px] font-bold text-black"
                              >
                                Couverture
                              </button>
                            )}
                          </div>
                        </div>
                      ))}
                    </div>
                  </div>
                )}

                {/* 9:16 Live Preview Box */}
                {previewUrl && (
                  <div className="relative mt-3 rounded-2xl bg-black overflow-hidden flex items-center justify-center border border-border aspect-[9/16] max-h-56 mx-auto">
                    {mediaType === "video" ? (
                      <video src={previewUrl} controls className="h-full w-full object-cover" />
                    ) : (
                      <img src={previewUrl} className="h-full w-full object-cover" />
                    )}
                    <button
                      type="button"
                      onClick={() => {
                        setPreviewUrl("");
                        setMediaUrl("");
                        setSelectedFile(null);
                        setSelectedImages([]);
                      }}
                      className="absolute top-2 right-2 rounded-full bg-black/60 p-1.5 text-white hover:bg-black"
                    >
                      <X className="h-4 w-4" />
                    </button>
                  </div>
                )}
              </div>

              {/* Title & Description */}
              <div>
                <label className="text-xs font-semibold text-muted">Titre du contenu</label>
                <input
                  type="text"
                  required
                  value={title}
                  onChange={(e) => setTitle(e.target.value)}
                  placeholder="ex: Secret du façonnage des jarres en terre cuite"
                  className="mt-1 w-full rounded-2xl bg-raised px-4 py-2.5 text-sm outline-none border border-border"
                />
              </div>

              <div>
                <label className="text-xs font-semibold text-muted">Description & Détails</label>
                <textarea
                  rows={3}
                  value={description}
                  onChange={(e) => setDescription(e.target.value)}
                  placeholder="Racontez l'histoire, la technique ou l'émotion de ce moment..."
                  className="mt-1 w-full rounded-2xl bg-raised p-4 text-sm outline-none border border-border"
                />
              </div>

              {/* Video Duration (if video) */}
              {mediaType === "video" && (
                <div>
                  <label className="text-xs font-semibold text-muted flex items-center gap-1">
                    <Clock className="h-3.5 w-3.5" /> Durée de la vidéo
                  </label>
                  <input
                    type="text"
                    value={duration}
                    onChange={(e) => setDuration(e.target.value)}
                    placeholder="ex: 0:45"
                    className="mt-1 w-full rounded-2xl bg-raised px-4 py-2.5 text-sm outline-none border border-border"
                  />
                </div>
              )}

              {/* Editable City & Category */}
              <div className="grid grid-cols-2 gap-3">
                <div>
                  <label className="text-xs font-semibold text-muted flex items-center gap-1">
                    <MapPin className="h-3.5 w-3.5" /> Ville
                  </label>
                  <select
                    value={selectedCity}
                    onChange={(e) => setSelectedCity(e.target.value)}
                    className="mt-1 w-full rounded-2xl bg-raised px-3 py-2.5 text-xs outline-none border border-border"
                  >
                    {BENIN_CITIES.map((c) => (
                      <option key={c} value={c}>{c}</option>
                    ))}
                    <option value="Autre">+ Ajouter une ville</option>
                  </select>
                  {selectedCity === "Autre" && (
                    <input
                      type="text"
                      required
                      value={customCity}
                      onChange={(e) => setCustomCity(e.target.value)}
                      placeholder="Saisissez la ville..."
                      className="mt-2 w-full rounded-2xl bg-raised px-3 py-2 text-xs border border-amber-400"
                    />
                  )}
                </div>

                <div>
                  <label className="text-xs font-semibold text-muted flex items-center gap-1">
                    <Tag className="h-3.5 w-3.5" /> Catégorie
                  </label>
                  <select
                    value={selectedCategory}
                    onChange={(e) => setSelectedCategory(e.target.value)}
                    className="mt-1 w-full rounded-2xl bg-raised px-3 py-2.5 text-xs outline-none border border-border"
                  >
                    {CONTENT_CATEGORIES.map((cat) => (
                      <option key={cat} value={cat}>{cat}</option>
                    ))}
                    <option value="Autre">+ Autre catégorie</option>
                  </select>
                  {selectedCategory === "Autre" && (
                    <input
                      type="text"
                      required
                      value={customCategory}
                      onChange={(e) => setCustomCategory(e.target.value)}
                      placeholder="Saisissez la catégorie..."
                      className="mt-2 w-full rounded-2xl bg-raised px-3 py-2 text-xs border border-amber-400"
                    />
                  )}
                </div>
              </div>

              {/* Download Permission Switch */}
              <div className="flex items-center justify-between rounded-2xl bg-raised p-4 border border-border">
                <div>
                  <p className="text-xs font-bold">Autoriser le téléchargement direct</p>
                  <p className="text-[11px] text-muted">Permet aux voyageurs d'enregistrer ce média sur leur appareil.</p>
                </div>
                <input
                  type="checkbox"
                  checked={allowDownload}
                  onChange={(e) => setAllowDownload(e.target.checked)}
                  className="h-5 w-5 accent-amber-500 rounded cursor-pointer"
                />
              </div>

              {/* Actions */}
              <div className="flex justify-end gap-3 pt-4 border-t border-border">
                <button
                  type="button"
                  onClick={() => setDialogOpen(false)}
                  className="rounded-2xl px-5 py-2.5 text-xs font-semibold text-muted hover:bg-raised transition-colors"
                >
                  Annuler
                </button>
                <button
                  type="submit"
                  disabled={isUploading}
                  className="flex items-center gap-2 rounded-2xl bg-amber-400 px-6 py-2.5 text-xs font-bold text-black hover:bg-amber-300 transition-all shadow-md disabled:opacity-50"
                >
                  {isUploading ? (
                    <span>Publication en cours...</span>
                  ) : (
                    <>
                      <Check className="h-4 w-4" />
                      {editingItem ? "Enregistrer" : "Publier maintenant"}
                    </>
                  )}
                </button>
              </div>
            </form>
          </div>
        </div>
      )}
    </div>
  );
}

