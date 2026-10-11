import { useEffect, useMemo, useRef, useState } from "react";
import { createFileRoute, useNavigate } from "@tanstack/react-router";
import { createExperienceInDb, uploadExperienceImages } from "@/lib/yonwa/supabase";
import { useYonwa, type YonwaState } from "@/lib/yonwa/store";
import { Button } from "@/components/ui/button";
import { Input, Label } from "@/components/ui/input";
import { CITIES, CATEGORY_META, type Category, type City } from "@/lib/yonwa/types";
import { toast } from "sonner";
import { LocationPicker } from "@/components/location-picker";
import { Upload, Plus, X, Star, Image as ImageIcon } from "lucide-react";

export const Route = createFileRoute("/publish")({ component: PublishExperience });

function PublishExperience() {
  const navigate = useNavigate();
  const user = useYonwa((s: YonwaState) => s.user);
  const setAuth = useYonwa((s: YonwaState) => s.setAuthOpen);
  const fileInputRef = useRef<HTMLInputElement>(null);

  const [title, setTitle] = useState("");
  const [tagline, setTagline] = useState("");
  const [description, setDescription] = useState("");
  const [city, setCity] = useState<string>("Cotonou");
  const [customCity, setCustomCity] = useState("");
  const [isCustomCity, setIsCustomCity] = useState(false);

  const [category, setCategory] = useState<string>("culture");
  const [customCategory, setCustomCategory] = useState("");
  const [isCustomCategory, setIsCustomCategory] = useState(false);

  const [price, setPrice] = useState(15000);
  const [duration, setDuration] = useState("2 h");
  const [groupSize, setGroupSize] = useState("2-6 personnes");
  const [selectedImages, setSelectedImages] = useState<File[]>([]);
  const [allowDownload, setAllowDownload] = useState(true);
  const [latitude, setLatitude] = useState(6.3703);
  const [longitude, setLongitude] = useState(2.3912);
  const [loading, setLoading] = useState(false);

  const currentUser = user;
  const imagePreviews = useMemo(
    () => selectedImages.map((file) => URL.createObjectURL(file)),
    [selectedImages],
  );

  useEffect(() => () => imagePreviews.forEach((url) => URL.revokeObjectURL(url)), [imagePreviews]);

  if (!currentUser) {
    return (
      <div className="mx-auto max-w-sm px-6 py-20 text-center">
        <h1 className="font-display text-2xl font-medium">Publier une expérience</h1>
        <p className="mt-2 text-sm text-muted">Connecte-toi en tant qu'artisan ou guide pour publier une offre.</p>
        <Button className="mt-6" onClick={() => setAuth(true)}>
          Se connecter
        </Button>
      </div>
    );
  }

  function handleAddFiles(files: FileList | File[] | null) {
    if (!files) return;
    const incoming = Array.from(files);
    if (!incoming.length) return;
    setSelectedImages((prev) => {
      const combined = [...prev, ...incoming];
      if (combined.length > 10) {
        toast.info("Maximum 10 photos. Les 10 premières ont été conservées.");
        return combined.slice(0, 10);
      }
      return combined;
    });
  }

  function removeImage(index: number) {
    setSelectedImages((prev) => prev.filter((_, i) => i !== index));
    toast.info("Photo retirée.");
  }

  function setAsCover(index: number) {
    if (index <= 0 || index >= selectedImages.length) return;
    const file = selectedImages[index];
    const newFiles = [file, ...selectedImages.slice(0, index), ...selectedImages.slice(index + 1)];
    setSelectedImages(newFiles);
    toast.success("Photo définie comme Couverture !");
  }

  async function handleSubmit(e: React.FormEvent) {
    e.preventDefault();
    if (!currentUser) return;
    if (!title.trim() || !description.trim()) {
      toast.error("Remplis au moins le titre et la description.");
      return;
    }
    setLoading(true);
    try {
      if (!selectedImages.length) {
        toast.error("Choisis au moins une image pour ton expérience.");
        return;
      }

      const finalCity = isCustomCity ? (customCity.trim() || city) : city;
      const finalCategory = isCustomCategory ? (customCategory.trim() || category) : category;

      toast.info(`Téléversement de ${selectedImages.length} image(s)...`);
      const images = await uploadExperienceImages(selectedImages, currentUser.id);

      const created = await createExperienceInDb({
        title,
        tagline: tagline.trim() || title,
        description,
        city: finalCity as City,
        category: finalCategory as Category,
        guideName: currentUser.displayName,
        guideId: currentUser.id,
        priceFcfa: price,
        duration,
        groupSize,
        images,
        latitude,
        longitude,
        allowDownload,
      });

      if (created) {
        useYonwa.getState().addExperience(created);
      }

      toast.success("Expérience publiée avec succès !");
      void navigate({ to: "/explore" });
    } catch (err: any) {
      toast.error(err?.message || "Erreur lors de la publication. Vérifie ta connexion.");
    } finally {
      setLoading(false);
    }
  }

  return (
    <div className="px-4 pt-6 md:px-8">
      <div className="mx-auto max-w-2xl">
        <h1 className="font-display text-3xl font-medium md:text-4xl">Publier une expérience</h1>
        <p className="mt-1 text-sm text-muted">Partage ton savoir-faire et accueille les voyageurs chez toi au Bénin.</p>

        <form onSubmit={handleSubmit} className="mt-8 space-y-5 rounded-[28px] bg-surface p-6 shadow-[var(--shadow-border)]">
          <div>
            <Label htmlFor="t">Titre de l'expérience</Label>
            <Input id="t" required value={title} onChange={(e) => setTitle(e.target.value)} placeholder="ex: Atelier de poterie traditionnelle à Sè" />
          </div>

          <div>
            <Label htmlFor="tg">Sous-titre / Accroche</Label>
            <Input id="tg" value={tagline} onChange={(e) => setTagline(e.target.value)} placeholder="ex: Façonnez l'argile au cœur du village" />
          </div>

          <div className="grid gap-4 sm:grid-cols-2">
            {/* Ville selection or Custom edit */}
            <div>
              <div className="flex items-center justify-between">
                <Label>Ville</Label>
                <button
                  type="button"
                  onClick={() => setIsCustomCity(!isCustomCity)}
                  className="text-xs font-semibold text-accent-blue hover:underline"
                >
                  {isCustomCity ? "Choisir dans la liste" : "+ Autre ville"}
                </button>
              </div>
              {isCustomCity ? (
                <Input
                  value={customCity}
                  onChange={(e) => setCustomCity(e.target.value)}
                  placeholder="Tapez le nom de votre ville..."
                  className="mt-1"
                />
              ) : (
                <select value={city} onChange={(e) => setCity(e.target.value)} className="mt-1 h-11 w-full rounded-2xl bg-raised px-4 text-sm font-medium outline-none">
                  {CITIES.map((c) => (
                    <option key={c} value={c}>
                      {c}
                    </option>
                  ))}
                </select>
              )}
            </div>

            {/* Category selection or Custom edit */}
            <div>
              <div className="flex items-center justify-between">
                <Label>Catégorie</Label>
                <button
                  type="button"
                  onClick={() => setIsCustomCategory(!isCustomCategory)}
                  className="text-xs font-semibold text-accent-blue hover:underline"
                >
                  {isCustomCategory ? "Choisir dans la liste" : "+ Autre catégorie"}
                </button>
              </div>
              {isCustomCategory ? (
                <Input
                  value={customCategory}
                  onChange={(e) => setCustomCategory(e.target.value)}
                  placeholder="Tapez le nom de votre catégorie..."
                  className="mt-1"
                />
              ) : (
                <select value={category} onChange={(e) => setCategory(e.target.value)} className="mt-1 h-11 w-full rounded-2xl bg-raised px-4 text-sm font-medium outline-none">
                  {Object.entries(CATEGORY_META).map(([k, v]) => (
                    <option key={k} value={k}>
                      {v.label}
                    </option>
                  ))}
                </select>
              )}
            </div>
          </div>

          <div>
            <Label htmlFor="d">Description complète</Label>
            <textarea
              id="d"
              required
              rows={4}
              value={description}
              onChange={(e) => setDescription(e.target.value)}
              placeholder="Explique le déroulement de l'immersion, ce que les participants vont vivre et apprendre..."
              className="w-full rounded-2xl bg-raised p-4 text-sm outline-none placeholder:text-faint"
            />
          </div>

          <div className="grid gap-4 sm:grid-cols-3">
            <div>
              <Label htmlFor="p">Prix (FCFA)</Label>
              <Input id="p" type="number" required value={price} onChange={(e) => setPrice(Number(e.target.value))} />
            </div>
            <div>
              <Label htmlFor="dur">Durée</Label>
              <Input id="dur" value={duration} onChange={(e) => setDuration(e.target.value)} placeholder="ex: 2 h 30" />
            </div>
            <div>
              <Label htmlFor="gs">Taille du groupe</Label>
              <Input id="gs" value={groupSize} onChange={(e) => setGroupSize(e.target.value)} placeholder="ex: 2-6 personnes" />
            </div>
          </div>

          {/* Multiple Images & Cover Selection */}
          <div className="space-y-3">
            <div className="flex items-center justify-between">
              <div>
                <Label htmlFor="img" className="text-sm font-semibold">Photos de l'expérience</Label>
                <p className="text-xs text-muted">
                  Ajoutez plusieurs photos (jusqu'à 10). La 1ère photo sera la Couverture ⭐.
                </p>
              </div>
              <span className="rounded-full bg-raised px-2.5 py-1 text-xs font-bold text-muted">
                {selectedImages.length} / 10
              </span>
            </div>

            {/* Drag & Drop Upload Zone */}
            <div
              onDragOver={(e) => {
                e.preventDefault();
                e.stopPropagation();
              }}
              onDrop={(e) => {
                e.preventDefault();
                e.stopPropagation();
                handleAddFiles(e.dataTransfer.files);
              }}
              onClick={() => fileInputRef.current?.click()}
              className="group flex flex-col items-center justify-center rounded-2xl border-2 border-dashed border-border bg-raised/40 p-6 text-center transition-all hover:border-amber-400/60 hover:bg-raised/70 cursor-pointer"
            >
              <div className="flex h-12 w-12 items-center justify-center rounded-full bg-amber-400/10 text-amber-500 transition-transform group-hover:scale-110">
                <Upload className="h-6 w-6" />
              </div>
              <p className="mt-3 text-xs font-bold text-foreground">
                Cliquez pour choisir des photos ou glissez-déposez ici
              </p>
              <p className="mt-1 text-[11px] text-muted">
                JPG, PNG, WebP ou AVIF acceptés • Vous pouvez sélectionner plusieurs photos à la fois
              </p>
              <input
                ref={fileInputRef}
                id="img"
                type="file"
                accept="image/jpeg,image/png,image/webp,image/avif"
                multiple
                className="hidden"
                onChange={(e) => {
                  handleAddFiles(e.target.files);
                  e.target.value = "";
                }}
              />
            </div>

            {/* Thumbnail preview grid */}
            {imagePreviews.length > 0 && (
              <div className="space-y-2">
                <div className="flex items-center justify-between pt-1">
                  <span className="text-xs font-semibold text-muted">
                    Photos sélectionnées (cliquez sur "En couverture" pour changer la photo principale)
                  </span>
                  {selectedImages.length < 10 && (
                    <button
                      type="button"
                      onClick={() => fileInputRef.current?.click()}
                      className="flex items-center gap-1 text-xs font-bold text-accent-blue hover:underline"
                    >
                      <Plus className="h-3.5 w-3.5" /> Ajouter d'autres photos
                    </button>
                  )}
                </div>

                <div className="grid grid-cols-2 gap-3 sm:grid-cols-4">
                  {imagePreviews.map((src, index) => {
                    const isCover = index === 0;
                    return (
                      <div
                        key={src}
                        className={`group relative aspect-square overflow-hidden rounded-2xl border-2 transition-all ${
                          isCover ? "border-amber-400 ring-2 ring-amber-400/40 shadow-md" : "border-border hover:border-muted"
                        }`}
                      >
                        <img src={src} alt={`Aperçu ${index + 1}`} className="h-full w-full object-cover" />

                        {/* Cover badge */}
                        {isCover && (
                          <div className="absolute left-1.5 top-1.5 flex items-center gap-1 rounded-md bg-amber-400 px-2 py-0.5 text-[10px] font-bold text-black shadow">
                            <Star className="h-3 w-3 fill-black" /> COUVERTURE
                          </div>
                        )}

                        {/* Delete button top right */}
                        <button
                          type="button"
                          onClick={(e) => {
                            e.stopPropagation();
                            removeImage(index);
                          }}
                          className="absolute right-1.5 top-1.5 flex h-6 w-6 items-center justify-center rounded-full bg-black/70 text-white transition hover:bg-red-500 shadow"
                          title="Supprimer cette photo"
                        >
                          <X className="h-3.5 w-3.5" />
                        </button>

                        {/* Set as cover button */}
                        {!isCover && (
                          <button
                            type="button"
                            onClick={(e) => {
                              e.stopPropagation();
                              setAsCover(index);
                            }}
                            className="absolute bottom-1.5 inset-x-1.5 rounded-lg bg-black/80 py-1 text-[10px] font-bold text-amber-300 backdrop-blur hover:bg-amber-400 hover:text-black transition text-center"
                          >
                            En couverture ⭐
                          </button>
                        )}
                      </div>
                    );
                  })}
                </div>
              </div>
            )}
          </div>

          {/* Allow Download Switch */}
          <div className="flex items-center justify-between rounded-2xl bg-raised p-4">
            <div>
              <p className="text-sm font-semibold">Autoriser le téléchargement des médias</p>
              <p className="text-xs text-muted">Permet aux voyageurs de sauvegarder vos photos/vidéos de démonstration.</p>
            </div>
            <input
              type="checkbox"
              checked={allowDownload}
              onChange={(e) => setAllowDownload(e.target.checked)}
              className="h-5 w-5 accent-amber-500"
            />
          </div>

          <div>
            <div className="flex items-end justify-between gap-3">
              <div>
                <Label>Emplacement GPS</Label>
                <p className="mt-1 text-xs text-muted">Choisis un point sur la carte ou utilise ta position actuelle.</p>
              </div>
              <Button
                type="button"
                size="sm"
                variant="outline"
                onClick={() => {
                  if (!navigator.geolocation) {
                    toast.error("La géolocalisation n'est pas disponible sur cet appareil.");
                    return;
                  }
                  navigator.geolocation.getCurrentPosition(
                    ({ coords }) => {
                      setLatitude(coords.latitude);
                      setLongitude(coords.longitude);
                      toast.success("Position actuelle utilisée.");
                    },
                    () => toast.error("Autorise la localisation pour utiliser ta position actuelle."),
                    { enableHighAccuracy: true, timeout: 10000 },
                  );
                }}
              >
                Ma position actuelle
              </Button>
            </div>
            <div className="mt-3">
              <LocationPicker latitude={latitude} longitude={longitude} onChange={(lat, lng) => { setLatitude(lat); setLongitude(lng); }} />
            </div>
            <div className="mt-3 grid gap-3 sm:grid-cols-2">
              <div>
                <Label htmlFor="latitude">Latitude</Label>
                <Input id="latitude" type="number" step="any" value={latitude} onChange={(e) => setLatitude(Number(e.target.value))} />
              </div>
              <div>
                <Label htmlFor="longitude">Longitude</Label>
                <Input id="longitude" type="number" step="any" value={longitude} onChange={(e) => setLongitude(Number(e.target.value))} />
              </div>
            </div>
          </div>

          <Button type="submit" size="lg" className="w-full" disabled={loading}>
            {loading ? "Publication en cours..." : "Publier sur Yonwa"}
          </Button>
        </form>
      </div>
    </div>
  );
}
