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

type GrioResult = {
  ok: true;
  message: string;
  experienceIds: string[];
  notice?: string;
  provider?: "Gemini" | "Mistral";
};

export async function askGrio({ data }: { data: GrioInput }): Promise<GrioResult> {
  const catalog = data.catalog?.length ? data.catalog : EXPERIENCES;
  const backend = getSupabase();

  if (!backend) {
    throw new Error("Grio est momentanément indisponible. Réessaie dans quelques instants.");
  }

  const { data: result, error } = await backend.functions.invoke("grio_agent", {
    body: {
      message: data.message,
      context: data.context,
      catalog,
      history: data.history ?? [],
      user: data.user ? { displayName: data.user.displayName, isArtisan: data.user.isArtisan } : null,
    },
  });

  if (error) throw await explainFunctionError(error);

  const agent = result as {
    message?: string;
    experienceIds?: string[];
    notice?: string;
    provider?: "Gemini" | "Mistral";
  } | null;

  if (!agent?.message?.trim()) {
    throw new Error("Grio n'a pas pu préparer de réponse. Réessaie dans un instant.");
  }

  return {
    ok: true,
    message: agent.message,
    notice: agent.notice,
    provider: agent.provider,
    experienceIds: (agent.experienceIds ?? [])
      .filter((id) => catalog.some((item) => item.id === id))
      .slice(0, 4),
  };
}

async function explainFunctionError(error: unknown): Promise<Error> {
  const candidate = error as { context?: unknown };
  const response = candidate.context instanceof Response ? candidate.context.clone() : null;
  let payload: { code?: string; error?: string } = {};

  if (response) {
    try {
      payload = await response.json();
    } catch {
      // Le statut HTTP suffit pour afficher un message compréhensible.
    }
  }

  // Cette erreur est construite par notre Edge Function : elle contient déjà
  // un résumé public par fournisseur, sans détails techniques ni secrets.
  if (payload.code === "AI_ALL_PROVIDERS_FAILED" && typeof payload.error === "string") {
    return new Error(payload.error);
  }

  const messages: Record<string, string> = {
    AI_CONFIG_MISSING: "Grio est momentanément indisponible. Réessaie dans quelques instants.",
    AI_REQUEST_INVALID: "Ton message est trop long ou incomplet. Corrige-le puis réessaie.",
    AI_INTERNAL_ERROR: "Grio a rencontré un imprévu. Réessaie dans quelques instants.",
    AI_ALL_PROVIDERS_FAILED: "Gemini et Mistral n'ont pas pu répondre pour le moment. Réessaie dans quelques instants.",
    AI_QUOTA_EXCEEDED: "Le service IA a atteint sa limite temporaire de demandes. Réessaie un peu plus tard.",
    AI_AUTH_FAILED: "Le service IA est momentanément indisponible. Notre équipe a été informée.",
    AI_INVALID_API_KEY: "Le service IA est momentanément indisponible. Notre équipe a été informée.",
    AI_MODEL_UNAVAILABLE: "Le service IA rencontre un problème temporaire. Réessaie dans quelques instants.",
    AI_REQUEST_REJECTED: "La demande n'a pas pu être traitée. Essaie de la reformuler.",
    AI_PROVIDER_REQUEST_REJECTED: "La demande n'a pas pu être traitée. Essaie de la reformuler.",
    AI_EMPTY_RESPONSE: "Grio n'a pas reçu de réponse exploitable. Réessaie dans un instant.",
    AI_TIMEOUT: "Le service IA met trop de temps à répondre. Réessaie dans quelques instants.",
    AI_NETWORK_ERROR: "La connexion au service IA est momentanément interrompue. Vérifie ta connexion puis réessaie.",
    AI_PROVIDER_UNAVAILABLE: "Le service IA est momentanément indisponible. Réessaie dans quelques instants.",
    AI_CONTENT_BLOCKED: "Je ne peux pas aider sur cette demande telle quelle. Essaie de la reformuler.",
    AUTH_REQUIRED: "Connecte-toi à Yonwa pour discuter avec Grio.",
    AUTH_INVALID: "Ta session a expiré. Reconnecte-toi puis réessaie.",
    SUPABASE_NOT_CONFIGURED: "Le service Yonwa est momentanément indisponible. Réessaie plus tard.",
  };

  if (payload.code && messages[payload.code]) return new Error(messages[payload.code]);
  if (response?.status === 404) return new Error("Grio est momentanément indisponible. Réessaie dans quelques instants.");
  if (response?.status === 401 || response?.status === 403) return new Error("Ta session a expiré. Reconnecte-toi puis réessaie.");
  if (response?.status === 429) return new Error("Grio reçoit beaucoup de demandes en ce moment. Réessaie dans quelques instants.");
  return new Error("Grio n'a pas pu traiter ta demande. Vérifie ta connexion puis réessaie.");
}
