import type { SupabaseClient } from "@supabase/supabase-js";
import { getSupabase } from "./supabase";

export type ArtisanApplication = Record<string, unknown> & { id: string; user_id: string; status: string; current_step: number };

export async function getMyArtisanApplication() {
  const sb = getSupabase();
  if (!sb) return null;
  const { data, error } = await sb.from("artisan_applications").select("*").maybeSingle();
  if (error) throw error;
  return data as ArtisanApplication | null;
}

export async function saveMyArtisanDraft(sb: SupabaseClient, userId: string, values: Record<string, unknown>) {
  const { data, error } = await sb.from("artisan_applications").update(values).eq("user_id", userId).eq("status", "draft").select().single();
  if (error) throw error;
  return data as ArtisanApplication;
}

export async function uploadArtisanFile(sb: SupabaseClient, userId: string, applicationId: string, file: File, kind: "identity" | "photo" | "video") {
  const safeName = file.name.replace(/[^a-zA-Z0-9._-]/g, "_");
  const path = `${userId}/${applicationId}/${kind}_${crypto.randomUUID()}_${safeName}`;
  const { error } = await sb.storage.from("artisan-applications").upload(path, file, { contentType: file.type, upsert: false });
  if (error) throw error;
  return path;
}

export async function reviewArtisanApplication(sb: SupabaseClient, id: string, status: "on_hold" | "approved" | "rejected", message: string) {
  const { data, error } = await sb.rpc("review_artisan_application", { p_application_id: id, p_status: status, p_message: message });
  if (error) throw error;
  return data;
}
