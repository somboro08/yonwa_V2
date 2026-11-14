import { EXPERIENCES } from "./data";
import type { ChatMessage, Experience, LocalUser } from "./types";
import { getSupabase } from "./supabase";

type GrioInput = {
  message: string;
  context?: string;
  catalog?: Experience[];
  history?: ChatMessage[];
  user?: LocalUser | null;
};

export async function askGrio({ data }: { data: GrioInput }) {
  const catalog = data.catalog?.length ? data.catalog : EXPERIENCES;
  const backend = getSupabase();

  if (backend) {
    try {
      const { data: result, error } = await backend.functions.invoke("grio_agent", {
        body: {
          message: data.message,
          context: data.context,
          catalog,
          history: data.history ?? [],
          user: data.user ? { displayName: data.user.displayName, isArtisan: data.user.isArtisan } : null,
        },
      });
      const agent = result as { message?: string; experienceIds?: string[] } | null;
      if (!error && agent?.message) {
        return {
          ok: true as const,
          message: agent.message,
          experienceIds: (agent.experienceIds ?? []).filter((id) => catalog.some((item) => item.id === id)).slice(0, 4),
        };
      }
      if (error) throw await explainFunctionError(error);
    } catch (error) {
      if (error instanceof Error) throw error;
      throw new Error("Le service Griot n'a pas pu être joint. Vérifie ta connexion puis réessaie.");
    }
  }

  return localGrio(data.message, catalog, data.user);
}

async function explainFunctionError(error: unknown): Promise<Error> {
  const candidate = error as { context?: unknown; message?: unknown };
  const response = candidate.context instanceof Response ? candidate.context.clone() : null;
  let payload: { code?: string; error?: string } = {};
  if (response) {
    try {
      payload = await response.json();
    } catch {
      // Fall through to the HTTP status or SDK message.
    }
  }
  const code = payload.code;
  const message = code === "AI_CONFIG_MISSING"
    ? "Griot n'est pas configuré : ajoute GEMINI_API_KEY aux secrets Supabase (Mistral reste disponible en secours)."
    : code === "AI_INVALID_API_KEY"
      ? "La clé API Gemini ou Mistral est invalide. Vérifie les secrets Supabase."
      : code === "AI_QUOTA_EXCEEDED"
        ? "Le quota Gemini/Mistral est atteint. Vérifie les limites et la facturation du fournisseur."
        : code === "AI_MODEL_UNAVAILABLE"
          ? "Le modèle configuré est introuvable ou inaccessible pour cette clé."
          : code === "AUTH_REQUIRED" || code === "AUTH_INVALID"
            ? "Connecte-toi à Yonwa pour discuter avec Griot."
            : code === "AI_PROVIDER_UNAVAILABLE"
              ? "Les fournisseurs IA n'ont pas pu traiter la demande. Réessaie plus tard."
              : response?.status === 404
                ? "La fonction Supabase grio_agent n'est pas déployée."
                : payload.error || (typeof candidate.message === "string" ? candidate.message : "Erreur du service Griot.");
  return new Error(message);
}

function localGrio(query: string, catalog: Experience[], user?: LocalUser | null) {
  const normalized = query.toLowerCase().normalize("NFD").replace(/[\u0300-\u036f]/g, "");
  const words = normalized.split(/\s+/).filter((word) => word.length > 2);
  const scored = catalog.map((experience) => {
    const haystack = `${experience.title} ${experience.tagline} ${experience.city} ${experience.category} ${experience.guideName} ${experience.description} ${experience.includes.join(" ")}`
      .toLowerCase()
      .normalize("NFD")
      .replace(/[\u0300-\u036f]/g, "");
    const score = words.reduce((total, word) => total + (haystack.includes(word) ? 3 : 0), 0)
      + (normalized.includes(experience.city.toLowerCase().normalize("NFD").replace(/[\u0300-\u036f]/g, "")) ? 4 : 0);
    return { experience, score };
  }).filter((item) => item.score > 0).sort((a, b) => b.score - a.score).slice(0, 4);

  if (!scored.length) {
    return {
      ok: true as const,
      message: user
        ? `Je peux t'aider a trouver une immersion, ${user.displayName}. Essaie une ville, une activite, un budget ou le nom d'un guide.`
        : "Je peux chercher une immersion par ville, activite, budget ou guide. Que veux-tu vivre au Benin ?",
      experienceIds: [] as string[],
    };
  }

  const names = scored.map((item) => item.experience.title).join(", ");
  return {
    ok: true as const,
    message: `J'ai trouve ${scored.length} piste${scored.length > 1 ? "s" : ""} pour toi : ${names}. Ouvre une carte pour voir les photos, le lieu et reserver.`,
    experienceIds: scored.map((item) => item.experience.id),
  };
}
