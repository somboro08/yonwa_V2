import { createClient, type SupabaseClient, type User as SupabaseUser } from "@supabase/supabase-js";
import { EXPERIENCES } from "./data";
import { EVENTS } from "./data";
import { randomUuid } from "./format";
import type { AvailableSlot, Booking, ChatMessage, Conversation, EventComment, EventItem, EventMedia, Experience, ImmersiveComment, ImmersiveContent, LocalUser, Message, Notification, Review, ScratchCard, Ticket, TimeSlot } from "./types";

function envUrl() {
  return (
    (import.meta.env.VITE_SUPABASE_URL as string | undefined) || ""
  );
}
function envKey() {
  return (
    (import.meta.env.VITE_SUPABASE_ANON_KEY as string | undefined) || ""
  );
}

let client: SupabaseClient | null = null;

export function getSupabase(): SupabaseClient | null {
  const url = envUrl();
  const key = envKey();
  if (!url || !key) return null;
  if (!client) {
    client = createClient(url, key, {
      auth: {
        persistSession: true,
        autoRefreshToken: true,
        detectSessionInUrl: true,
      },
    });
  }
  return client;
}

export function isSupabaseConfigured() {
  return Boolean(envUrl() && envKey());
}

export function mapExperienceRow(row: Record<string, unknown>): Experience {
  return {
    id: String(row.id),
    title: String(row.title ?? ""),
    tagline: String(row.tagline ?? ""),
    description: String(row.description ?? ""),
    includes: Array.isArray(row.includes)
      ? (row.includes as string[])
      : ["Guide local certifié", "Immersion authentique", "Boisson d'accueil"],
    city: (row.city as Experience["city"]) ?? "Cotonou",
    category: (row.category as Experience["category"]) ?? "culture",
    guideName: String(row.guide_name ?? "Artisan Local"),
    guideId: String(row.guide_id ?? "guide-local"),
    guideBio: String(row.guide_bio ?? "Artisan passionné et gardien du savoir-faire béninois."),
    images: Array.isArray(row.images) && (row.images as string[]).length > 0
      ? (row.images as string[])
      : ["https://images.unsplash.com/photo-1516450360452-9312f5e86fc7?auto=format&fit=crop&w=1200&q=80"],
    rating: Number(row.rating ?? 4.8),
    reviewCount: Number(row.review_count ?? 12),
    bookingsCount: Number(row.bookings_count ?? 25),
    duration: String(row.duration ?? "2 h"),
    groupSize: String(row.group_size ?? "2-6 personnes"),
    priceFcfa: Number(row.price_fcfa ?? 15000),
    latitude: Number(row.latitude ?? 6.3703),
    longitude: Number(row.longitude ?? 2.3912),
  };
}

// ─────────────────────────────────────────────────────────────
// EXPERIENCES
// ─────────────────────────────────────────────────────────────

export async function loadExperiences(): Promise<Experience[]> {
  const sb = getSupabase();
  if (!sb) return EXPERIENCES;
  try {
    const { data, error } = await sb
      .from("experiences")
      .select("*")
      .eq("is_active", true)
      .order("created_at", { ascending: false });
    if (error || !data?.length) return EXPERIENCES;
    return data.map((r) => mapExperienceRow(r as Record<string, unknown>));
  } catch {
    return EXPERIENCES;
  }
}

export async function loadExperienceById(id: string): Promise<Experience | null> {
  const sb = getSupabase();
  if (!sb) return EXPERIENCES.find((e) => e.id === id) ?? null;
  try {
    const { data, error } = await sb
      .from("experiences")
      .select("*")
      .eq("id", id)
      .maybeSingle();
    if (error || !data) return EXPERIENCES.find((e) => e.id === id) ?? null;
    return mapExperienceRow(data as Record<string, unknown>);
  } catch {
    return EXPERIENCES.find((e) => e.id === id) ?? null;
  }
}

export async function loadEvents(): Promise<EventItem[]> {
  const sb = getSupabase();
  if (!sb) return EVENTS;
  try {
    const { data, error } = await sb.from("events").select("*").eq("is_active", true).order("event_date");
    if (error || !data?.length) return EVENTS;
    return data.map((row) => ({
      id: String(row.id),
      title: String(row.title ?? ""),
      subtitle: String(row.subtitle ?? ""),
      description: String(row.description ?? ""),
      city: (row.city as EventItem["city"]) ?? "Cotonou",
      posterUrl: String(row.poster_url ?? ""),
      eventDate: String(row.event_date ?? new Date().toISOString()),
    }));
  } catch {
    return EVENTS;
  }
}

export async function loadEventMedia(eventId: string): Promise<EventMedia[]> {
  const sb = getSupabase();
  if (!sb) return [];
  const { data, error } = await sb.from("event_media").select("*").eq("event_id", eventId).order("order_index");
  if (error || !data) return [];
  return data.map((row) => ({ id: String(row.id), eventId: String(row.event_id), mediaUrl: String(row.media_url), mediaType: row.media_type === "video" ? "video" : "image", title: row.title ? String(row.title) : undefined, year: row.year == null ? undefined : Number(row.year) }));
}

export async function loadEventComments(eventId: string): Promise<EventComment[]> {
  const sb = getSupabase();
  if (!sb) return [];
  const { data, error } = await sb.from("event_comments").select("*").eq("event_id", eventId).order("created_at", { ascending: false });
  if (error || !data) return [];
  // `event_comments.user_id` references auth.users, so PostgREST cannot embed
  // `profiles` (no FK) — the embed used to answer 400 and broke the comments.
  const userIds = [...new Set(data.map((row) => String(row.user_id)).filter(Boolean))];
  const names = new Map<string, string>();
  if (userIds.length) {
    const { data: profiles } = await sb.from("profiles").select("id, display_name").in("id", userIds);
    for (const profile of profiles ?? []) names.set(String(profile.id), String(profile.display_name ?? ""));
  }
  return data.map((row) => ({
    id: String(row.id),
    eventId: String(row.event_id),
    author: names.get(String(row.user_id)) || "Voyageur Yonwa",
    content: String(row.content ?? ""),
    createdAt: String(row.created_at ?? new Date().toISOString()),
  }));
}

export async function createEventInDb(input: { title: string; subtitle?: string; description?: string; city: string; posterUrl?: string; eventDate: string }): Promise<EventItem> {
  const sb = getSupabase();
  if (!sb) throw new Error("Supabase non configuré");
  const { data, error } = await sb.from("events").insert({ title: input.title.trim(), subtitle: input.subtitle ?? "", description: input.description ?? "", city: input.city, poster_url: input.posterUrl ?? "", event_date: input.eventDate, is_active: true }).select("*").single();
  if (error || !data) throw error ?? new Error("Événement impossible à créer");
  return { id: String(data.id), title: String(data.title), subtitle: String(data.subtitle ?? ""), description: String(data.description ?? ""), city: (String(data.city ?? "Cotonou") as EventItem["city"]), posterUrl: String(data.poster_url ?? ""), eventDate: String(data.event_date ?? input.eventDate) };
}

export async function deleteEventInDb(eventId: string): Promise<void> {
  const sb = getSupabase();
  if (!sb) throw new Error("Supabase non configuré");
  const { error } = await sb.from("events").delete().eq("id", eventId);
  if (error) throw error;
}

export async function createEventComment(eventId: string, userId: string, content: string): Promise<EventComment> {
  const sb = getSupabase();
  if (!sb) throw new Error("Supabase non configuré");
  const { data, error } = await sb.from("event_comments").insert({ event_id: eventId, user_id: userId, content: content.trim() }).select("*").single();
  if (error || !data) throw error ?? new Error("Commentaire impossible à publier");
  return { id: String(data.id), eventId: String(data.event_id), author: "Moi", content: String(data.content), createdAt: String(data.created_at ?? new Date().toISOString()) };
}

export async function loadAvailableSlotsDetailed(artisanId: string, date: string, experienceId: string): Promise<AvailableSlot[]> {
  const sb = getSupabase();
  if (!sb || !date) return [];
  try {
    const { data, error } = await sb.rpc("get_available_slots", {
      p_artisan_id: artisanId,
      p_date: date,
      p_experience_id: experienceId,
    });
    if (error || !Array.isArray(data)) return [];
    return data.map((row) => {
      const value = row as { id?: string; title?: string; start_time?: string; end_time?: string };
      return { id: String(value.id ?? ""), title: value.title, startTime: String(value.start_time ?? "").slice(0, 5), endTime: String(value.end_time ?? "").slice(0, 5) };
    }).filter((slot) => slot.id && slot.startTime);
  } catch {
    return [];
  }
}

export async function loadAvailableSlots(artisanId: string, date: string, experienceId: string): Promise<string[]> {
  const slots = await loadAvailableSlotsDetailed(artisanId, date, experienceId);
  return slots.map((slot) => slot.startTime);
}

export async function createExperienceInDb(exp: Partial<Experience> & { allowDownload?: boolean }): Promise<Experience | null> {
  const sb = getSupabase();
  if (!sb) return null;
  try {
    const { data, error } = await sb.rpc("create_experience", {
      p_title: exp.title,
      p_tagline: exp.tagline,
      p_description: exp.description,
      p_city: exp.city,
      p_category: exp.category,
      p_guide_name: exp.guideName,
      p_guide_id: exp.guideId,
      p_images: exp.images ?? [],
      p_videos: [],
      p_duration: exp.duration,
      p_group_size: exp.groupSize,
      p_price_fcfa: exp.priceFcfa ?? 0,
      p_latitude: exp.latitude ?? 6.37,
      p_longitude: exp.longitude ?? 2.39,
      p_allow_download: exp.allowDownload ?? true,
    });
    if (error || !data) {
      // Fallback to direct insert if RPC has parameter mismatch or RLS
      const { data: directData, error: directErr } = await sb
        .from("experiences")
        .insert({
          title: exp.title,
          tagline: exp.tagline,
          description: exp.description,
          city: exp.city,
          category: exp.category,
          guide_name: exp.guideName,
          guide_id: exp.guideId,
          images: exp.images ?? [],
          videos: [],
          duration: exp.duration,
          group_size: exp.groupSize,
          price_fcfa: exp.priceFcfa ?? 0,
          latitude: exp.latitude ?? 6.37,
          longitude: exp.longitude ?? 2.39,
          allow_download: exp.allowDownload ?? true,
          is_active: true,
        })
        .select("*")
        .single();
      if (directErr || !directData) throw error ?? directErr ?? new Error("Publication impossible");
      return mapExperienceRow(directData as Record<string, unknown>);
    }
    return mapExperienceRow(data as Record<string, unknown>);
  } catch (err) {
    console.error("Error creating experience:", err);
    throw err;
  }
}

export async function uploadExperienceImages(files: File[], userId: string): Promise<string[]> {
  const sb = getSupabase();
  if (!sb) {
    return files.map((f) => URL.createObjectURL(f));
  }

  const urls: string[] = [];
  for (const file of files) {
    const extension = file.name.split(".").pop()?.toLowerCase().replace(/[^a-z0-9]/g, "") || "jpg";
    const path = `${userId}/${Date.now()}-${randomUuid()}.${extension}`;
    const { error } = await sb.storage.from("experience-images").upload(path, file, {
      contentType: file.type || "image/jpeg",
      upsert: true,
    });
    if (error) {
      console.warn("Storage upload error for experience image:", error);
      throw new Error(humanizeStorageError(error, file));
    }
    urls.push(sb.storage.from("experience-images").getPublicUrl(path).data.publicUrl);
  }
  return urls;
}

function mapImmersiveContentRow(row: Record<string, unknown>): ImmersiveContent {
  const profile = row.profiles as { display_name?: string } | null | undefined;
  const experience = row.experiences as { title?: string } | null | undefined;
  return {
    id: String(row.id),
    artisanId: String(row.artisan_id),
    experienceId: row.experience_id ? String(row.experience_id) : undefined,
    title: String(row.title ?? ""),
    description: row.description ? String(row.description) : undefined,
    mediaUrl: String(row.media_url ?? ""),
    mediaType: row.media_type === "video" ? "video" : "image",
    thumbnailUrl: row.thumbnail_url ? String(row.thumbnail_url) : undefined,
    durationSeconds: row.duration_seconds == null ? undefined : Number(row.duration_seconds),
    allowDownload: Boolean(row.allow_download),
    viewCount: Number(row.view_count ?? 0),
    reactionCount: Number(row.reaction_count ?? 0),
    commentCount: Number(row.comment_count ?? 0),
    savedCount: Number(row.saved_count ?? 0),
    createdAt: String(row.created_at ?? new Date().toISOString()),
    artisanName: profile?.display_name ? String(profile.display_name) : undefined,
    experienceTitle: experience?.title ? String(experience.title) : undefined,
  };
}

function mapImmersiveCommentRow(row: Record<string, unknown>): ImmersiveComment {
  const profile = row.profiles as { display_name?: string } | null | undefined;
  return {
    id: String(row.id),
    contentId: String(row.content_id),
    userId: String(row.user_id),
    author: String(profile?.display_name ?? "Voyageur Yonwa"),
    body: String(row.body ?? ""),
    parentId: row.parent_id ? String(row.parent_id) : undefined,
    likeCount: Number(row.like_count ?? 0),
    createdAt: String(row.created_at ?? new Date().toISOString()),
  };
}

/** Mirrors the `immersive-media` bucket configuration (see supabase migrations). */
export const IMMERSIVE_MAX_BYTES = 100 * 1024 * 1024;
const IMMERSIVE_ALLOWED_TYPES = [
  "image/jpeg",
  "image/png",
  "image/webp",
  "image/avif",
  "video/mp4",
  "video/webm",
  "video/quicktime",
];
const EXTENSION_TYPES: Record<string, string> = {
  jpg: "image/jpeg",
  jpeg: "image/jpeg",
  png: "image/png",
  webp: "image/webp",
  avif: "image/avif",
  mp4: "video/mp4",
  // .m4v is an MP4 container, but browsers report the non-bucket MIME
  // `video/x-m4v`, which the storage refuses.
  m4v: "video/mp4",
  mov: "video/quicktime",
  webm: "video/webm",
};

/**
 * Browsers do not always fill `File.type` (and report odd values such as
 * `video/x-m4v`), which the bucket rejects with an empty-bodied 400. Resolve
 * the type ourselves so the upload always carries an accepted MIME.
 */
function resolveContentType(file: File): string {
  const declared = file.type.toLowerCase();
  if (declared && IMMERSIVE_ALLOWED_TYPES.includes(declared)) return declared;
  const extension = file.name.split(".").pop()?.toLowerCase().replace(/[^a-z0-9]/g, "") || "";
  return EXTENSION_TYPES[extension] || declared || "application/octet-stream";
}

function humanizeStorageError(error: { message?: string } | null | undefined, file?: File): string {
  const raw = String(error?.message ?? "").toLowerCase();
  const maxMb = Math.round(IMMERSIVE_MAX_BYTES / 1048576);
  const label = file ? `« ${file.name} »` : "Ce fichier";
  if (raw.includes("exceeded") || raw.includes("size") || (file && file.size > IMMERSIVE_MAX_BYTES)) {
    return `${label} pèse trop : maximum ${maxMb} Mo. Exporte la vidéo en 720p ou coupe-la avant de publier.`;
  }
  if (raw.includes("mime") || raw.includes("content-type") || raw.includes("invalid")) {
    return "Format non accepté. Vidéo : MP4, MOV ou WebM — photo : JPG, PNG, WebP ou AVIF.";
  }
  if (raw.includes("row-level security") || raw.includes("403") || raw.includes("unauthorized") || raw.includes("not authorized")) {
    return "Session expirée ou droits insuffisants : reconnecte-toi, puis relance la publication.";
  }
  if (raw.includes("bucket not found")) {
    return "Le stockage média n'est pas disponible sur le backend.";
  }
  if (raw.includes("duplicate") || raw.includes("already exists")) {
    return "Ce fichier existe déjà dans ta galerie.";
  }
  if (raw.includes("fetch") || raw.includes("network")) {
    return "Connexion interrompue pendant l'envoi. Vérifie le réseau et réessaie.";
  }
  return `Échec de l'envoi du média${raw ? ` : ${raw}` : "."}`;
}

export async function uploadImmersiveMedia(file: File, userId: string): Promise<{ url: string; mediaType: "image" | "video" }> {
  const sb = getSupabase();
  if (!sb) throw new Error("Supabase non configuré");

  if (file.size > IMMERSIVE_MAX_BYTES) throw new Error(humanizeStorageError(null, file));
  const contentType = resolveContentType(file);
  if (!IMMERSIVE_ALLOWED_TYPES.includes(contentType)) throw new Error(humanizeStorageError(null, file));

  const { data: sessionData } = await sb.auth.getSession();
  if (!sessionData.session) throw new Error("Connecte-toi avant de publier un média.");

  const extension = file.name.split(".").pop()?.toLowerCase().replace(/[^a-z0-9]/g, "") || (contentType.startsWith("video/") ? "mp4" : "jpg");
  const mediaType: "image" | "video" = contentType.startsWith("video/") ? "video" : "image";
  const path = `${userId}/${Date.now()}-${randomUuid()}.${extension}`;
  const { error } = await sb.storage.from("immersive-media").upload(path, file, { contentType });
  if (error) throw new Error(humanizeStorageError(error, file));
  return { url: sb.storage.from("immersive-media").getPublicUrl(path).data.publicUrl, mediaType };
}

export async function loadArtisanContents(artisanId: string, limit = 20, offset = 0): Promise<ImmersiveContent[]> {
  const sb = getSupabase();
  if (!sb) return [];
  const { data, error } = await sb
    .from("immersive_contents")
    .select("*, profiles!immersive_contents_artisan_id_profiles_fkey(display_name), experiences(title)")
    .eq("artisan_id", artisanId)
    .eq("is_active", true)
    .order("created_at", { ascending: false })
    .range(offset, offset + limit - 1);
  if (error || !data) return [];
  return data.map((row) => mapImmersiveContentRow(row as Record<string, unknown>));
}

export async function loadPublicImmersiveFeed(limit = 50, offset = 0, artisanId?: string): Promise<ImmersiveContent[]> {
  const sb = getSupabase();
  if (!sb) return [];
  let query = sb
    .from("immersive_contents")
    .select("*, profiles!immersive_contents_artisan_id_profiles_fkey(display_name), experiences(title)")
    .eq("is_active", true)
    .order("created_at", { ascending: false })
    .range(offset, offset + limit - 1);
  if (artisanId) {
    query = query.eq("artisan_id", artisanId);
  }
  const { data, error } = await query;
  if (error || !data) return [];
  return data.map((row) => mapImmersiveContentRow(row as Record<string, unknown>));
}



export async function loadExperienceContents(experienceId: string, artisanId: string, limit = 6): Promise<ImmersiveContent[]> {
  const sb = getSupabase();
  if (!sb) return [];
  const { data, error } = await sb
    .from("immersive_contents")
    .select("*, profiles!immersive_contents_artisan_id_profiles_fkey(display_name), experiences(title)")
    .eq("artisan_id", artisanId)
    .eq("is_active", true)
    .or(`experience_id.eq.${experienceId},experience_id.is.null`)
    .order("created_at", { ascending: false })
    .limit(limit);
  if (error || !data) return [];
  return data.map((row) => mapImmersiveContentRow(row as Record<string, unknown>));
}

export async function loadImmersiveContent(contentId: string): Promise<ImmersiveContent | null> {
  const sb = getSupabase();
  if (!sb) return null;
  const { data, error } = await sb
    .from("immersive_contents")
    .select("*, profiles!immersive_contents_artisan_id_profiles_fkey(display_name), experiences(title)")
    .eq("id", contentId)
    .maybeSingle();
  if (error || !data) return null;
  void sb.from("immersive_contents").update({ view_count: Number(data.view_count ?? 0) + 1 }).eq("id", contentId);
  return mapImmersiveContentRow(data as Record<string, unknown>);
}

export async function createImmersiveContent(input: Omit<ImmersiveContent, "id" | "viewCount" | "reactionCount" | "commentCount" | "savedCount" | "createdAt">): Promise<ImmersiveContent> {
  const sb = getSupabase();
  if (!sb) throw new Error("Supabase non configuré");
  const { data: sessionData } = await sb.auth.getSession();
  const authUserId = sessionData.session?.user.id;
  if (!authUserId) throw new Error("Connecte-toi avant de publier un contenu.");
  if (authUserId !== input.artisanId) throw new Error("Tu ne peux publier que sur ton propre profil.");
  const { data, error } = await sb.from("immersive_contents").insert({
    artisan_id: input.artisanId,
    experience_id: input.experienceId ?? null,
    title: input.title.trim(),
    description: input.description?.trim() || null,
    media_url: input.mediaUrl,
    media_type: input.mediaType,
    thumbnail_url: input.thumbnailUrl ?? null,
    duration_seconds: input.durationSeconds ?? null,
    allow_download: input.allowDownload,
    is_active: true,
  }).select("*, profiles!immersive_contents_artisan_id_profiles_fkey(display_name), experiences(title)").single();
  if (error || !data) throw error ?? new Error("Contenu impossible à créer");
  return mapImmersiveContentRow(data as Record<string, unknown>);
}

export async function updateImmersiveContent(contentId: string, input: Partial<Pick<ImmersiveContent, "title" | "description" | "experienceId" | "allowDownload" | "mediaUrl" | "mediaType" | "durationSeconds">>): Promise<void> {
  const sb = getSupabase();
  if (!sb) throw new Error("Supabase non configuré");
  const payload: Record<string, unknown> = { updated_at: new Date().toISOString() };
  if (input.title !== undefined) payload.title = input.title.trim();
  if (input.description !== undefined) payload.description = input.description?.trim() || null;
  if (input.experienceId !== undefined) payload.experience_id = input.experienceId || null;
  if (input.allowDownload !== undefined) payload.allow_download = input.allowDownload;
  if (input.mediaUrl !== undefined) payload.media_url = input.mediaUrl;
  if (input.mediaType !== undefined) payload.media_type = input.mediaType;
  if (input.durationSeconds !== undefined) payload.duration_seconds = input.durationSeconds;
  const { error } = await sb.from("immersive_contents").update(payload).eq("id", contentId);
  if (error) throw error;
}

export async function deleteImmersiveContent(contentId: string): Promise<void> {
  const sb = getSupabase();
  if (!sb) throw new Error("Supabase non configuré");
  const { error } = await sb.from("immersive_contents").update({ is_active: false }).eq("id", contentId);
  if (error) throw error;
}

export async function loadImmersiveComments(contentId: string): Promise<ImmersiveComment[]> {
  const sb = getSupabase();
  if (!sb) return [];
  const { data, error } = await sb
    .from("immersive_content_comments")
    .select("*, profiles!immersive_comments_user_id_profiles_fkey(display_name)")
    .eq("content_id", contentId)
    .order("created_at", { ascending: true });
  if (error || !data) return [];
  return data.map((row) => mapImmersiveCommentRow(row as Record<string, unknown>));
}

export async function createImmersiveComment(contentId: string, userId: string, body: string, parentId?: string): Promise<ImmersiveComment> {
  const sb = getSupabase();
  if (!sb) throw new Error("Supabase non configuré");
  const { data, error } = await sb.from("immersive_content_comments").insert({ content_id: contentId, user_id: userId, body: body.trim(), parent_id: parentId ?? null }).select("*, profiles!immersive_comments_user_id_profiles_fkey(display_name)").single();
  if (error || !data) throw error ?? new Error("Commentaire impossible à publier");
  return mapImmersiveCommentRow(data as Record<string, unknown>);
}

export async function toggleImmersiveReaction(contentId: string, userId: string): Promise<"liked" | "unliked"> {
  const sb = getSupabase();
  if (!sb) throw new Error("Supabase non configuré");
  const { data } = await sb.from("immersive_content_reactions").select("content_id").eq("content_id", contentId).eq("user_id", userId).maybeSingle();
  if (data) {
    const { error } = await sb.from("immersive_content_reactions").delete().eq("content_id", contentId).eq("user_id", userId);
    if (error) throw error;
    return "unliked";
  }
  const { error } = await sb.from("immersive_content_reactions").insert({ content_id: contentId, user_id: userId });
  if (error) throw error;
  return "liked";
}

export async function toggleImmersiveSave(contentId: string, userId: string): Promise<"saved" | "unsaved"> {
  const sb = getSupabase();
  if (!sb) throw new Error("Supabase non configuré");
  const { data } = await sb.from("immersive_content_saves").select("content_id").eq("content_id", contentId).eq("user_id", userId).maybeSingle();
  if (data) {
    const { error } = await sb.from("immersive_content_saves").delete().eq("content_id", contentId).eq("user_id", userId);
    if (error) throw error;
    return "unsaved";
  }
  const { error } = await sb.from("immersive_content_saves").insert({ content_id: contentId, user_id: userId });
  if (error) throw error;
  return "saved";
}

export async function toggleImmersiveCommentLike(commentId: string, userId: string): Promise<void> {
  const sb = getSupabase();
  if (!sb) throw new Error("Supabase non configuré");
  const { data } = await sb.from("immersive_comment_likes").select("comment_id").eq("comment_id", commentId).eq("user_id", userId).maybeSingle();
  if (data) {
    const { error } = await sb.from("immersive_comment_likes").delete().eq("comment_id", commentId).eq("user_id", userId);
    if (error) throw error;
    return;
  }
  const { error } = await sb.from("immersive_comment_likes").insert({ comment_id: commentId, user_id: userId });
  if (error) throw error;
}

// ─────────────────────────────────────────────────────────────
// BOOKINGS
// ─────────────────────────────────────────────────────────────

export async function loadBookings(userId: string): Promise<Booking[]> {
  const sb = getSupabase();
  if (!sb) return [];
  try {
    const { data, error } = await sb
      .from("bookings")
      .select("*")
      .eq("user_id", userId)
      .order("created_at", { ascending: false });
    if (error || !data) return [];
    return data.map((b) => ({
      id: String(b.id),
      experienceId: String(b.experience_id ?? ""),
      experienceTitle: String(b.experience_title ?? "Expérience"),
      experienceImageUrl: String(
        b.experience_image_url ??
          "https://images.unsplash.com/photo-1516450360452-9312f5e86fc7?auto=format&fit=crop&w=600&q=80"
      ),
      fullName: String(b.full_name ?? ""),
      phone: String(b.phone ?? ""),
      participants: Number(b.participants ?? 1),
      date: String(b.date ?? new Date().toISOString()),
      slot: String(b.slot ?? b.note ?? "09:00"),
      totalFcfa: Number(b.total_fcfa ?? 0),
      status: (b.status as Booking["status"]) ?? "confirmée",
      paymentMethod: (b.payment_method as Booking["paymentMethod"]) ?? "mobile",
      paymentStatus: (b.payment_status as Booking["paymentStatus"]) ?? "pending",
      ticketCount: Number(b.ticket_count ?? 0),
      createdAt: String(b.created_at ?? new Date().toISOString()),
    }));
  } catch {
    return [];
  }
}

export async function createBookingInDb(booking: Omit<Booking, "id" | "createdAt" | "status"> & { userId: string; timeSlotId?: string }): Promise<Booking | null> {
  const sb = getSupabase();
  if (!sb) return null;
  try {
    const { data, error } = await sb.rpc("create_booking", {
      p_experience_id: booking.experienceId,
      p_experience_title: booking.experienceTitle,
      p_experience_image_url: booking.experienceImageUrl,
      p_user_id: booking.userId,
      p_full_name: booking.fullName,
      p_phone: booking.phone,
      p_participants: booking.participants,
      p_date: booking.date,
      p_total_fcfa: booking.totalFcfa,
      p_status: "pending",
      p_payment_method: booking.paymentMethod,
      p_payment_status: booking.paymentMethod === "espèces" ? "pending" : "pending",
      p_note: booking.slot,
      p_time_slot_id: booking.timeSlotId ?? null,
    });
    if (error || !data) throw error ?? new Error("Réservation impossible");
    const row = (Array.isArray(data) ? data[0] : data) as Record<string, unknown>;
    return mapBookingRow(row, booking.slot, booking.paymentMethod);
  } catch (err) {
    console.error("Error creating booking:", err);
    throw err;
  }
}

export async function cancelBookingInDb(bookingId: string): Promise<boolean> {
  const sb = getSupabase();
  if (!sb) return false;
  try {
    const { error } = await sb
      .from("bookings")
      .update({ status: "annulée" })
      .eq("id", bookingId);
    return !error;
  } catch {
    return false;
  }
}

function mapBookingRow(row: Record<string, unknown>, slot = String(row.note ?? "09:00"), paymentMethod = (row.payment_method as Booking["paymentMethod"]) ?? "mobile"): Booking {
  return {
    id: String(row.id),
    experienceId: String(row.experience_id ?? ""),
    experienceTitle: String(row.experience_title ?? "Expérience"),
    experienceImageUrl: String(row.experience_image_url ?? ""),
    fullName: String(row.full_name ?? ""),
    phone: String(row.phone ?? ""),
    participants: Number(row.participants ?? 1),
    date: String(row.date ?? new Date().toISOString()),
    slot,
    totalFcfa: Number(row.total_fcfa ?? 0),
    status: (row.status as Booking["status"]) ?? "en attente",
    paymentMethod,
    paymentStatus: (row.payment_status as Booking["paymentStatus"]) ?? "pending",
    createdAt: String(row.created_at ?? new Date().toISOString()),
  };
}

// ─────────────────────────────────────────────────────────────
// REVIEWS
// ─────────────────────────────────────────────────────────────

export async function loadReviews(experienceId: string): Promise<Review[]> {
  const sb = getSupabase();
  if (!sb) return [];
  try {
    const { data, error } = await sb
      .from("reviews")
      .select("*")
      .eq("experience_id", experienceId)
      .order("created_at", { ascending: false });
    if (error || !data) return [];
    // `reviews.user_id` references auth.users, not profiles: PostgREST has no
    // FK to embed, so the old `profiles!reviews_user_id_fkey` select answered
    // 400 (PGRST200) and the reviews never loaded. Batch-lookup the authors.
    const userIds = [...new Set(data.map((row) => String(row.user_id)).filter(Boolean))];
    const names = new Map<string, string>();
    if (userIds.length) {
      const { data: profiles } = await sb.from("profiles").select("id, display_name").in("id", userIds);
      for (const profile of profiles ?? []) names.set(String(profile.id), String(profile.display_name ?? ""));
    }
    return data.map((r) => ({
      id: String(r.id),
      experienceId: String(r.experience_id),
      author: names.get(String(r.user_id)) || "Voyageur Yonwa",
      rating: Number(r.rating ?? 5),
      comment: String(r.comment ?? ""),
      createdAt: String(r.created_at ?? new Date().toISOString()),
    }));
  } catch {
    return [];
  }
}

export async function createReviewInDb(review: {
  experienceId: string;
  userId: string;
  rating: number;
  comment: string;
}): Promise<Review | null> {
  const sb = getSupabase();
  if (!sb) return null;
  try {
    const { data, error } = await sb
      .from("reviews")
      .insert({
        experience_id: review.experienceId,
        user_id: review.userId,
        rating: review.rating,
        comment: review.comment,
      })
      .select("*")
      .single();
    if (error || !data) throw error ?? new Error("Avis impossible à publier");
    // No reviews → profiles FK either: fetch the author name in a second query.
    const { data: profile } = await sb
      .from("profiles")
      .select("display_name")
      .eq("id", review.userId)
      .maybeSingle();
    return {
      id: String(data.id),
      experienceId: String(data.experience_id),
      author: String(profile?.display_name) || "Voyageur Yonwa",
      rating: Number(data.rating),
      comment: String(data.comment),
      createdAt: String(data.created_at ?? new Date().toISOString()),
    };
  } catch (err) {
    console.error("Error creating review:", err);
    throw err instanceof Error
      ? err
      : new Error("Avis impossible à publier, réessaie dans un instant.");
  }
}

// ─────────────────────────────────────────────────────────────
// FAVORITES
// ─────────────────────────────────────────────────────────────

export async function loadFavorites(userId: string): Promise<string[]> {
  const sb = getSupabase();
  if (!sb) return [];
  try {
    const { data, error } = await sb
      .from("favorites")
      .select("experience_id")
      .eq("user_id", userId);
    if (error || !data) return [];
    return data.map((f) => String(f.experience_id));
  } catch {
    return [];
  }
}

export async function toggleFavoriteInDb(userId: string, experienceId: string, isFav: boolean): Promise<boolean> {
  const sb = getSupabase();
  if (!sb) return false;
  try {
    if (isFav) {
      const { error } = await sb
        .from("favorites")
        .delete()
        .eq("user_id", userId)
        .eq("experience_id", experienceId);
      if (error) return false;
    } else {
      const { error } = await sb
        .from("favorites")
        .insert({ user_id: userId, experience_id: experienceId });
      if (error) return false;
    }
    return true;
  } catch {
    return false;
  }
}

// ─────────────────────────────────────────────────────────────
// AUTHENTICATION & PROFILES
// ─────────────────────────────────────────────────────────────

export async function getSupabaseSession() {
  const sb = getSupabase();
  if (!sb) return null;
  const { data } = await sb.auth.getSession();
  return data.session;
}

export async function fetchProfile(userId: string): Promise<LocalUser | null> {
  const sb = getSupabase();
  if (!sb) return null;
  try {
    const { data, error } = await sb
      .from("profiles")
      .select("*")
      .eq("id", userId)
      .maybeSingle();
    if (error || !data) return null;
    return {
      id: String(data.id),
      displayName: String(data.display_name ?? String(data.email ?? "").split("@")[0] ?? "Voyageur"),
      email: String(data.email ?? ""),
      phone: String(data.phone ?? ""),
      bio: String(data.bio ?? ""),
      avatarUrl: data.avatar_url ? String(data.avatar_url) : undefined,
      isArtisan: Boolean(data.is_artisan),
      isAdmin: Boolean(data.is_admin),
    };
  } catch {
    return null;
  }
}

export async function getLocalUser(user: SupabaseUser): Promise<LocalUser> {
  let profile = await fetchProfile(user.id);
  if (!profile) {
    const sb = getSupabase();
    if (sb) {
      await sb.rpc("upsert_profile", {
        p_id: user.id,
        p_email: user.email ?? "",
        p_display_name: String(user.user_metadata?.display_name ?? user.email?.split("@")[0] ?? "Voyageur"),
      });
      profile = await fetchProfile(user.id);
    }
  }
  return profile ?? {
    id: user.id,
    displayName: String(user.user_metadata?.display_name ?? user.email?.split("@")[0] ?? "Voyageur"),
    email: user.email ?? "",
    phone: String(user.user_metadata?.phone ?? ""),
    bio: String(user.user_metadata?.bio ?? ""),
    avatarUrl: user.user_metadata?.avatar_url ? String(user.user_metadata.avatar_url) : undefined,
    isArtisan: false,
    isAdmin: Boolean(user.user_metadata?.is_admin),
  };
}

export async function loadTicketsForBooking(bookingId: string): Promise<Ticket[]> {
  const sb = getSupabase();
  if (!sb) return [];
  const { data, error } = await sb.from("tickets").select("*").eq("booking_id", bookingId).order("created_at");
  if (error || !data) return [];
  return data.map((row) => ({
    id: String(row.id), bookingId: String(row.booking_id), experienceId: String(row.experience_id),
    ticketCode: String(row.ticket_code), qrToken: String(row.qr_token), status: row.status as Ticket["status"],
    ticketType: String(row.ticket_type ?? "PAID"), validFrom: row.valid_from ? String(row.valid_from) : undefined,
    validUntil: row.valid_until ? String(row.valid_until) : undefined,
  }));
}

export async function loadTickets(userId: string): Promise<Ticket[]> {
  const sb = getSupabase();
  if (!sb) return [];
  const { data, error } = await sb.from("tickets").select("*").eq("purchaser_user_id", userId).order("created_at", { ascending: false });
  if (error || !data) return [];
  return data.map((row) => ({
    id: String(row.id), bookingId: String(row.booking_id), experienceId: String(row.experience_id),
    ticketCode: String(row.ticket_code), qrToken: String(row.qr_token), status: row.status as Ticket["status"],
    ticketType: String(row.ticket_type ?? "PAID"), validFrom: row.valid_from ? String(row.valid_from) : undefined,
    validUntil: row.valid_until ? String(row.valid_until) : undefined,
  }));
}

export async function validateTicket(input: { qrToken?: string; ticketCode?: string }) {
  const sb = getSupabase();
  if (!sb) throw new Error("Supabase non configuré");
  const { data, error } = await sb.functions.invoke("validate_ticket", { body: input });
  if (error) throw error;
  return data as Record<string, unknown>;
}

export async function loadScratchCards(userId: string): Promise<ScratchCard[]> {
  const sb = getSupabase();
  if (!sb) return [];
  const { data, error } = await sb.from("scratch_cards").select("*").eq("user_id", userId).order("created_at", { ascending: false });
  if (error || !data) return [];
  return data.map((row) => ({
    id: String(row.id), status: row.status as ScratchCard["status"], rewardType: row.reward_type ? String(row.reward_type) : undefined,
    rewardValue: row.reward_value == null ? undefined : Number(row.reward_value), experienceId: row.experience_id ? String(row.experience_id) : undefined,
    expiresAt: row.expires_at ? String(row.expires_at) : undefined,
  }));
}

export async function revealScratchCard(cardId: string): Promise<ScratchCard> {
  const sb = getSupabase();
  if (!sb) throw new Error("Supabase non configuré");
  const { data: rawData, error } = await sb.functions.invoke("reveal_scratch_card", { body: { card_id: cardId } });
  const data = rawData as { reward?: Record<string, unknown> } | null;
  if (error || !data?.reward) throw error ?? new Error("Carte impossible à révéler");
  const reward = data.reward;
  return { id: String(reward.id), status: reward.status as ScratchCard["status"], rewardType: String(reward.reward_type ?? "NONE"), rewardValue: Number(reward.reward_value ?? 0) };
}

export async function updateProfileInDb(userId: string, updates: Partial<LocalUser>): Promise<boolean> {
  const sb = getSupabase();
  if (!sb) return false;
  try {
    const payload: Record<string, unknown> = {};
    if (updates.displayName !== undefined) payload.display_name = updates.displayName;
    if (updates.phone !== undefined) payload.phone = updates.phone;
    if (updates.bio !== undefined) payload.bio = updates.bio;
    const { error } = await sb.from("profiles").update(payload)
      .eq("id", userId);
    return !error;
  } catch {
    return false;
  }
}

export async function uploadAvatarInDb(userId: string, file: File): Promise<string> {
  const sb = getSupabase();
  if (!sb) throw new Error("Supabase non configuré");
  const extension = file.name.split(".").pop()?.toLowerCase().replace(/[^a-z0-9]/g, "") || "jpg";
  const path = `${userId}/avatar-${Date.now()}.${extension}`;
  const { error } = await sb.storage.from("avatars").upload(path, file);
  if (error) throw error;
  const url = sb.storage.from("avatars").getPublicUrl(path).data.publicUrl;
  const { error: profileError } = await sb.from("profiles").update({ avatar_url: url }).eq("id", userId);
  if (profileError) throw profileError;
  return url;
}

export async function loadChatHistory(userId: string): Promise<ChatMessage[]> {
  const sb = getSupabase();
  if (!sb) return [];
  const { data, error } = await sb.from("chat_messages").select("*").eq("user_id", userId).order("timestamp");
  if (error || !data) return [];
  return data.map((row) => ({
    id: String(row.id),
    role: row.role === "assistant" ? "assistant" : "user",
    content: String(row.content ?? ""),
    experienceIds: row.experience_id ? [String(row.experience_id)] : [],
    experienceId: row.experience_id ? String(row.experience_id) : undefined,
    createdAt: String(row.timestamp ?? new Date().toISOString()),
  }));
}

export async function saveChatMessage(userId: string, message: ChatMessage): Promise<void> {
  const sb = getSupabase();
  if (!sb) return;
  const { error } = await sb.from("chat_messages").insert({
    user_id: userId,
    role: message.role,
    content: message.content,
    experience_id: message.experienceId ?? message.experienceIds[0] ?? null,
    timestamp: message.createdAt,
  });
  if (error) throw error;
}

export async function loadNotifications(userId: string): Promise<Notification[]> {
  const sb = getSupabase();
  if (!sb) return [];
  const { data, error } = await sb.from("notifications").select("*").eq("user_id", userId).order("created_at", { ascending: false });
  if (error || !data) return [];
  return data.map((row) => ({
    id: String(row.id),
    title: String(row.title ?? "Notification Yonwa"),
    body: String(row.body ?? ""),
    type: String(row.type ?? "general"),
    read: Boolean(row.read_at),
    createdAt: String(row.created_at ?? new Date().toISOString()),
    actionUrl: row.action_url ? String(row.action_url) : undefined,
  }));
}

export async function markNotificationRead(userId: string, notificationId: string): Promise<void> {
  const sb = getSupabase();
  if (!sb) return;
  await sb.from("notifications").update({ read_at: new Date().toISOString() }).eq("id", notificationId).eq("user_id", userId);
}

export async function loadConversations(userId: string): Promise<Conversation[]> {
  const sb = getSupabase();
  if (!sb) return [];
  const { data, error } = await sb.from("conversations").select("*").order("last_message_at", { ascending: false });
  if (error || !data) return [];
  return data
    .filter((row) => String(row.participant_one) === userId || String(row.participant_two) === userId)
    .map(mapConversationRow);
}

function mapConversationRow(row: Record<string, unknown>): Conversation {
  return {
    id: String(row.id), bookingId: row.booking_id ? String(row.booking_id) : undefined,
    experienceId: row.experience_id ? String(row.experience_id) : undefined,
    experienceTitle: String(row.experience_title ?? "Conversation Yonwa"),
    participantOne: String(row.participant_one), participantTwo: String(row.participant_two),
    participantTwoName: row.participant_two_name ? String(row.participant_two_name) : undefined,
    lastMessage: row.last_message ? String(row.last_message) : undefined,
    lastMessageAt: row.last_message_at ? String(row.last_message_at) : undefined,
    createdAt: String(row.created_at ?? new Date().toISOString()),
  };
}

export async function getOrCreateConversation(input: {
  bookingId?: string; experienceId: string; experienceTitle: string;
  participantOne: string; participantTwo: string; participantTwoName?: string;
}): Promise<Conversation> {
  const sb = getSupabase();
  if (!sb) throw new Error("Supabase non configuré");
  const existing = await sb.from("conversations").select("*")
    .eq("booking_id", input.bookingId ?? "")
    .eq("participant_one", input.participantOne)
    .maybeSingle();
  if (existing.data) return mapConversationRow(existing.data as Record<string, unknown>);
  const { data, error } = await sb.from("conversations").insert({
    booking_id: input.bookingId ?? null, experience_id: input.experienceId,
    experience_title: input.experienceTitle, participant_one: input.participantOne,
    participant_two: input.participantTwo, participant_two_name: input.participantTwoName ?? "Artisan",
  }).select("*").single();
  if (error || !data) throw error ?? new Error("Conversation impossible à créer");
  return mapConversationRow(data as Record<string, unknown>);
}

export async function loadMessages(conversationId: string): Promise<Message[]> {
  const sb = getSupabase();
  if (!sb) return [];
  const { data, error } = await sb.from("messages").select("*").eq("conversation_id", conversationId).order("created_at");
  if (error || !data) return [];
  return data.map((row) => ({ id: String(row.id), conversationId: String(row.conversation_id), senderId: String(row.sender_id), content: String(row.content ?? ""), createdAt: String(row.created_at ?? new Date().toISOString()) }));
}

export async function sendMessage(conversationId: string, senderId: string, content: string): Promise<Message> {
  const sb = getSupabase();
  if (!sb) throw new Error("Supabase non configuré");
  const { data, error } = await sb.from("messages").insert({ conversation_id: conversationId, sender_id: senderId, content: content.trim() }).select("*").single();
  if (error || !data) throw error ?? new Error("Message impossible à envoyer");
  await sb.from("conversations").update({ last_message: content.trim(), last_message_at: new Date().toISOString() }).eq("id", conversationId);
  return { id: String(data.id), conversationId: String(data.conversation_id), senderId: String(data.sender_id), content: String(data.content), createdAt: String(data.created_at) };
}

export async function loadArtisanExperiences(guideId: string): Promise<Experience[]> {
  const sb = getSupabase();
  if (!sb) return EXPERIENCES.filter((experience) => experience.guideId === guideId);
  const { data, error } = await sb.from("experiences").select("*").eq("guide_id", guideId).order("created_at", { ascending: false });
  if (error || !data) return [];
  return data.map((row) => mapExperienceRow(row as Record<string, unknown>));
}

export async function loadArtisanSlots(artisanId: string): Promise<TimeSlot[]> {
  const sb = getSupabase();
  if (!sb) return [];
  const { data, error } = await sb.from("time_slots").select("*").eq("artisan_id", artisanId).order("valid_from").order("slot_date").order("start_time");
  if (error || !data) return [];
  return data.map((row) => ({ id: String(row.id), artisanId: String(row.artisan_id), experienceId: row.experience_id ? String(row.experience_id) : undefined, title: row.title ? String(row.title) : undefined, startTime: String(row.start_time).slice(0, 5), endTime: String(row.end_time).slice(0, 5), slotDate: row.slot_date ? String(row.slot_date) : undefined, recurrence: (row.recurrence as TimeSlot["recurrence"]) ?? "once", validFrom: row.valid_from ? String(row.valid_from) : undefined, validUntil: row.valid_until ? String(row.valid_until) : undefined, dayOfWeek: row.day_of_week == null ? undefined : Number(row.day_of_week), isActive: Boolean(row.is_active ?? true) }));
}

export async function createArtisanSlot(input: Omit<TimeSlot, "id">): Promise<TimeSlot> {
  const sb = getSupabase();
  if (!sb) throw new Error("Supabase non configuré");
  const { data: sessionData } = await sb.auth.getSession();
  const authUserId = sessionData.session?.user.id;
  if (!authUserId) throw new Error("Connecte-toi avant de modifier ton agenda.");
  if (authUserId !== input.artisanId) throw new Error("Tu ne peux modifier que ton propre agenda.");
  const { data, error } = await sb.from("time_slots").insert({ artisan_id: input.artisanId, experience_id: input.experienceId ?? null, title: input.title ?? null, start_time: input.startTime, end_time: input.endTime, slot_date: input.slotDate ?? null, recurrence: input.recurrence, valid_from: input.validFrom ?? null, valid_until: input.validUntil ?? null, day_of_week: input.dayOfWeek ?? null, is_active: input.isActive }).select("*").single();
  if (error || !data) throw error ?? new Error("Créneau impossible à créer");
  return { id: String(data.id), artisanId: String(data.artisan_id), experienceId: data.experience_id ? String(data.experience_id) : undefined, title: data.title ? String(data.title) : undefined, startTime: String(data.start_time).slice(0, 5), endTime: String(data.end_time).slice(0, 5), slotDate: data.slot_date ? String(data.slot_date) : undefined, recurrence: (data.recurrence as TimeSlot["recurrence"]) ?? "once", validFrom: data.valid_from ? String(data.valid_from) : undefined, validUntil: data.valid_until ? String(data.valid_until) : undefined, dayOfWeek: data.day_of_week == null ? undefined : Number(data.day_of_week), isActive: Boolean(data.is_active) };
}

export async function updateArtisanSlot(slotId: string, input: Omit<TimeSlot, "id">): Promise<TimeSlot> {
  const sb = getSupabase();
  if (!sb) throw new Error("Supabase non configuré");
  const { data: sessionData } = await sb.auth.getSession();
  const authUserId = sessionData.session?.user.id;
  if (!authUserId) throw new Error("Connecte-toi avant de modifier ton agenda.");
  if (authUserId !== input.artisanId) throw new Error("Tu ne peux modifier que ton propre agenda.");
  const { data, error } = await sb.from("time_slots").update({
    experience_id: input.experienceId ?? null,
    title: input.title ?? null,
    start_time: input.startTime,
    end_time: input.endTime,
    slot_date: input.slotDate ?? null,
    recurrence: input.recurrence,
    valid_from: input.validFrom ?? null,
    valid_until: input.validUntil ?? null,
    day_of_week: input.dayOfWeek ?? null,
    is_active: input.isActive,
  }).eq("id", slotId).eq("artisan_id", authUserId).select("*").single();
  if (error || !data) throw error ?? new Error("Créneau impossible à modifier");
  return { id: String(data.id), artisanId: String(data.artisan_id), experienceId: data.experience_id ? String(data.experience_id) : undefined, title: data.title ? String(data.title) : undefined, startTime: String(data.start_time).slice(0, 5), endTime: String(data.end_time).slice(0, 5), slotDate: data.slot_date ? String(data.slot_date) : undefined, recurrence: (data.recurrence as TimeSlot["recurrence"]) ?? "once", validFrom: data.valid_from ? String(data.valid_from) : undefined, validUntil: data.valid_until ? String(data.valid_until) : undefined, dayOfWeek: data.day_of_week == null ? undefined : Number(data.day_of_week), isActive: Boolean(data.is_active) };
}

export async function deleteArtisanSlot(slotId: string): Promise<void> {
  const sb = getSupabase();
  if (!sb) throw new Error("Supabase non configuré");
  const { error } = await sb.from("time_slots").delete().eq("id", slotId);
  if (error) throw error;
}

export async function signInSupabase(email: string, password?: string) {
  const sb = getSupabase();
  if (!sb) throw new Error("Supabase non configuré");
  if (!password) {
    // Demo mode login / magic link simulation
    const { data, error } = await sb.auth.signInWithPassword({
      email,
      password: "DefaultPassword123!",
    });
    if (error) {
      // Try signing up if password fails in demo
      const { data: upData, error: upError } = await sb.auth.signUp({
        email,
        password: "DefaultPassword123!",
        options: { data: { display_name: email.split("@")[0] } },
      });
      if (upError) throw upError;
      return upData.user;
    }
    return data.user;
  }
  const { data, error } = await sb.auth.signInWithPassword({ email, password });
  if (error) throw error;
  return data.user;
}

export async function signUpSupabase(email: string, password?: string, displayName?: string, phone?: string) {
  const sb = getSupabase();
  if (!sb) throw new Error("Supabase non configuré");
  const pass = password || "DefaultPassword123!";
  const { data, error } = await sb.auth.signUp({
    email,
    password: pass,
    options: {
      data: {
        display_name: displayName || email.split("@")[0],
        phone: phone || "",
      },
    },
  });
  if (error) throw error;
  return data.user;
}

const LOCAL_HOSTNAMES = new Set(["localhost", "127.0.0.1", "[::1]"]);

/** Domaine officiel de production — utilisée pour tous les retours OAuth hors dev. */
const PRODUCTION_HOST = "yonwa.korogone.site";
const PRODUCTION_ORIGIN = `https://${PRODUCTION_HOST}`;

function isPrivateHostname(hostname: string) {
  if (LOCAL_HOSTNAMES.has(hostname)) return true;
  const parts = hostname.split(".");
  if (parts.length !== 4 || parts.some((p) => !/^\d{1,3}$/.test(p) || Number(p) > 255)) return false;
  const [a] = parts.map(Number);
  return a === 10 || a === 192 || (a === 172 && parts[1] !== undefined && Number(parts[1]) >= 16 && Number(parts[1]) <= 31) || a === 127;
}

/**
 * URL de retour Google autorisée par la liste blanche Supabase.
 * - Production : toujours `https://yonwa.korogone.site/auth/callback`.
 * - Dev sur localhost : l'origine est déjà autorisée, on la garde.
 * - Dev via IP locale (http) : seul `localhost` est accepté en dev, on fait
 *   passer le popup par localhost (même serveur, même port) et on mémorise
 *   l'origine d'origine pour renvoyer la session à la fenêtre mère — sinon
 *   Supabase renverrait le popup vers son site_url (la page
 *   "Server is up and running." sur :8080).
 */
export function googleAuthTarget(): { redirectTo: string; acceptedOrigin: string } {
  const { protocol, hostname, port, origin } = window.location;
  if (LOCAL_HOSTNAMES.has(hostname)) {
    return { redirectTo: `${origin}/auth/callback`, acceptedOrigin: origin };
  }
  if (protocol === "https:" || hostname === PRODUCTION_HOST) {
    return { redirectTo: `${PRODUCTION_ORIGIN}/auth/callback`, acceptedOrigin: PRODUCTION_ORIGIN };
  }
  const bridgeOrigin = `http://localhost${port ? `:${port}` : ""}`;
  return {
    redirectTo: `${bridgeOrigin}/auth/callback?yonwa_origin=${encodeURIComponent(origin)}`,
    acceptedOrigin: bridgeOrigin,
  };
}

/** Valide l'origine renvoyée par le callback (IP privée / localhost, même port, même protocole). */
export function sanitizeYonwaOrigin(raw: string | null | undefined): string | null {
  if (!raw) return null;
  try {
    const url = new URL(raw);
    if (url.origin !== raw.trim()) return null;
    if (url.protocol !== "http:" && url.protocol !== "https:") return null;
    if (url.protocol !== window.location.protocol) return null;
    if (!isPrivateHostname(url.hostname.replace(/^\[|\]$/g, ""))) return null;
    if (url.port !== window.location.port) return null;
    return url.origin;
  } catch {
    return null;
  }
}

/** Reprend une session Google arrivée sur une autre origine (pont localhost). */
export async function adoptSupabaseSession(accessToken: string, refreshToken: string) {
  const sb = getSupabase();
  if (!sb) throw new Error("Supabase non configuré");
  const { error } = await sb.auth.setSession({ access_token: accessToken, refresh_token: refreshToken });
  if (error) throw error;
}

export async function signInWithGoogleSupabase(redirectTo: string) {
  const sb = getSupabase();
  if (!sb) throw new Error("Supabase non configuré");
  const { data, error } = await sb.auth.signInWithOAuth({
    provider: "google",
    options: { redirectTo, queryParams: { prompt: "select_account" }, skipBrowserRedirect: true },
  });
  if (error || !data?.url) throw error ?? new Error("Connexion Google indisponible");
  return data.url;
}

export async function signOutSupabase() {
  const sb = getSupabase();
  if (!sb) return;
  await sb.auth.signOut();
}
