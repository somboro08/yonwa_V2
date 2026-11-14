import { createClient } from "https://esm.sh/@supabase/supabase-js@2";

const cors = {
  "Access-Control-Allow-Origin": "*",
  "Access-Control-Allow-Headers": "authorization, x-client-info, apikey, content-type",
  "Access-Control-Allow-Methods": "POST, OPTIONS",
};

type Experience = {
  id: string;
  title: string;
  tagline?: string;
  description?: string;
  city: string;
  category: string;
  guideName?: string;
  duration?: string;
  groupSize?: string;
  priceFcfa?: number;
};
type ChatTurn = { role: string; content: string };
type AgentResult = { message?: string; experienceIds?: string[] };
type ProviderFailure = { provider: "Gemini" | "Mistral"; status: number; code: string; message: string };

class ModelError extends Error {
  failure: ProviderFailure;
  constructor(failure: ProviderFailure) {
    super(failure.message);
    this.failure = failure;
  }
}

function json(body: Record<string, unknown>, status = 200) {
  return new Response(JSON.stringify(body), { status, headers: { ...cors, "Content-Type": "application/json" } });
}

function modelText(value: unknown): string {
  if (typeof value === "string") return value;
  if (Array.isArray(value)) {
    return value.map((part) => typeof part === "string" ? part : typeof part?.text === "string" ? part.text : "").join("");
  }
  return "";
}

function parseAgentResult(value: unknown): AgentResult | null {
  const raw = modelText(value).replace(/^```(?:json)?\s*/i, "").replace(/\s*```$/, "").trim();
  if (!raw) return null;
  const candidate = raw.match(/\{[\s\S]*\}/)?.[0] ?? raw;
  try {
    const parsed = JSON.parse(candidate) as AgentResult;
    return typeof parsed.message === "string" && parsed.message.trim() ? parsed : null;
  } catch {
    return { message: raw, experienceIds: [] };
  }
}

const toolDescription = "Consulte le catalogue Yonwa seulement pour une demande de recommandations ou lorsqu'une réponse doit s'appuyer sur une offre précise et à jour (prix, ville, guide, durée ou détails). Ne l'utilise pas pour les salutations, la conversation générale, les conseils sans rapport avec une offre ou les suivis déjà couverts par l'historique.";
const mistralTools = [{
  type: "function",
  function: {
    name: "consult_catalogue",
    description: toolDescription,
    parameters: {
      type: "object",
      properties: {
        query: { type: "string", description: "Mots clés de l'expérience ou de l'activité recherchée" },
        city: { type: "string", description: "Ville souhaitée, si précisée" },
        category: { type: "string", description: "Catégorie souhaitée, si précisée" },
        maxPriceFcfa: { type: "number", description: "Budget maximal par personne en FCFA, si précisé" },
        experienceId: { type: "string", description: "Identifiant d'une expérience à détailler, si connu" },
      },
    },
  },
}];
const geminiTools = [{ functionDeclarations: [{
  name: "consult_catalogue",
  description: toolDescription,
  parameters: {
    type: "OBJECT",
    properties: {
      query: { type: "STRING", description: "Mots clés recherchés" },
      city: { type: "STRING", description: "Ville souhaitée, si précisée" },
      category: { type: "STRING", description: "Catégorie souhaitée, si précisée" },
      maxPriceFcfa: { type: "NUMBER", description: "Budget maximal par personne en FCFA, si précisé" },
      experienceId: { type: "STRING", description: "Identifiant à détailler, si connu" },
    },
  },
}] }];

function runCatalogTool(args: Record<string, unknown>, catalog: Experience[]) {
  const exactId = typeof args.experienceId === "string" ? args.experienceId : "";
  const city = typeof args.city === "string" ? args.city.trim().toLocaleLowerCase("fr") : "";
  const category = typeof args.category === "string" ? args.category.trim().toLocaleLowerCase("fr") : "";
  const query = typeof args.query === "string" ? args.query.trim().toLocaleLowerCase("fr") : "";
  const maxPrice = typeof args.maxPriceFcfa === "number" ? args.maxPriceFcfa : undefined;
  const words = query.split(/[^\p{L}\p{N}]+/u).filter((word) => word.length > 2);
  const matches = catalog
    .filter((item) => !exactId || item.id === exactId)
    .filter((item) => !city || item.city.toLocaleLowerCase("fr").includes(city))
    .filter((item) => !category || item.category.toLocaleLowerCase("fr").includes(category))
    .filter((item) => maxPrice === undefined || (item.priceFcfa ?? Number.MAX_SAFE_INTEGER) <= maxPrice)
    .map((item) => {
      const searchable = `${item.title} ${item.tagline ?? ""} ${item.description ?? ""} ${item.city} ${item.category}`.toLocaleLowerCase("fr");
      const score = words.reduce((total, word) => total + (searchable.includes(word) ? 1 : 0), 0);
      return { item, score };
    })
    .filter(({ score }) => words.length === 0 || score > 0)
    .sort((a, b) => b.score - a.score || (a.item.priceFcfa ?? 0) - (b.item.priceFcfa ?? 0))
    .slice(0, 8)
    .map(({ item }) => ({
      id: item.id,
      title: item.title,
      city: item.city,
      category: item.category,
      guideName: item.guideName ?? null,
      duration: item.duration ?? null,
      priceFcfa: item.priceFcfa ?? null,
      tagline: item.tagline ?? null,
      description: item.description ?? null,
    }));
  return { count: matches.length, experiences: matches };
}

function errorCode(status: number, details: string): string {
  const normalized = details.toLowerCase();
  if (status === 429 || status === 402 || normalized.includes("quota") || normalized.includes("rate limit") || normalized.includes("resource_exhausted") || normalized.includes("insufficient_quota") || normalized.includes("billing_hard_limit")) return "AI_QUOTA_EXCEEDED";
  if (status === 401 || status === 403 || normalized.includes("api key not valid") || normalized.includes("api_key_invalid") || normalized.includes("unauthorized")) return "AI_AUTH_FAILED";
  if (status === 404 || normalized.includes("model not found") || normalized.includes("not supported for generatecontent")) return "AI_MODEL_UNAVAILABLE";
  if (status === 400) return "AI_REQUEST_REJECTED";
  return "AI_PROVIDER_UNAVAILABLE";
}

async function throwProviderError(provider: "Gemini" | "Mistral", response: Response): Promise<never> {
  const details = await response.text();
  // Les détails restent dans les journaux serveur et ne sont jamais renvoyés au client.
  console.error("[" + provider + "] provider request failed", response.status, details.slice(0, 1000));
  throw new ModelError({
    provider,
    status: response.status,
    code: errorCode(response.status, details),
    message: "HTTP " + response.status,
  });
}

function failureFromError(provider: "Gemini" | "Mistral", error: unknown): ProviderFailure {
  if (error instanceof ModelError) return error.failure;
  const name = error instanceof Error ? error.name : "";
  const code = name === "TimeoutError" || name === "AbortError" ? "AI_TIMEOUT" : "AI_NETWORK_ERROR";
  return { provider, status: 0, code, message: error instanceof Error ? error.message : "Network error" };
}

function providerIssue(failure: ProviderFailure): string {
  switch (failure.code) {
    case "AI_QUOTA_EXCEEDED": return "a atteint temporairement sa limite de requêtes";
    case "AI_AUTH_FAILED":
    case "AI_NOT_CONFIGURED": return "n'est pas disponible actuellement";
    case "AI_MODEL_UNAVAILABLE": return "rencontre un problème avec son modèle de réponse";
    case "AI_REQUEST_REJECTED": return "n'a pas pu traiter la demande";
    case "AI_EMPTY_RESPONSE": return "n'a pas fourni de réponse exploitable";
    case "AI_TIMEOUT": return "met trop de temps à répondre";
    case "AI_NETWORK_ERROR": return "ne répond pas actuellement";
    default: return "est momentanément indisponible";
  }
}
function systemPrompt(displayName: string, isArtisan: boolean, context: string) {
  return `Tu es Griot, l'assistant conversationnel de Yonwa, une plateforme béninoise d'expériences culturelles. Comprends d'abord l'intention et réponds à la demande réelle avec naturel, chaleur et clarté. Tu peux converser, expliquer, aider à choisir et accompagner une tâche.

CATALOGUE ET CARTES
- Ne consulte pas consult_catalogue par réflexe. Pour une salutation, une question générale, un conseil culturel ou un suivi auquel l'historique suffit, réponds directement sans outil.
- Consulte-le si la personne demande des idées ou une comparaison d'expériences, ou si sa question porte sur une offre précise, son prix, sa ville, son guide, sa durée ou ses détails actuels.
- L'outil ne fournit pas les disponibilités en temps réel. Ne prétends jamais vérifier une date ni réserver, payer ou contacter un artisan.
- Les cartes ne sont utiles que pour une recommandation, une comparaison, une demande de détails sur une offre ou une prochaine action. Dans les autres réponses, renvoie experienceIds vide. Si tu ajoutes des cartes, sélectionne au maximum trois offres vraiment pertinentes, jamais tout le résultat de recherche.

STYLE ET FORMAT
- Réponds en français dans un ton humain, simple et direct. Commence par la réponse, sans longue introduction.
- Écris le champ message en Markdown lisible. Fais des paragraphes courts séparés par une ligne vide. Utilise **gras** avec parcimonie et des listes courtes quand elles clarifient.
- Pour une réponse simple, reste en une ou deux phrases sans titre. Pour une réponse en plusieurs parties, utilise des titres de niveau 3 avec ###. Utilise une citation Markdown seulement pour mettre en évidence un conseil ou une information importante.
- Évite les grands blocs, les répétitions, les titres inutiles et les listes qui mélangent plusieurs idées.
- N'invente aucun tarif, lieu, guide, disponibilité, condition ou détail absent de l'historique, du contexte ou du catalogue. Si une information manque, dis-le simplement et pose une seule question utile.

Termine la génération par un objet JSON valide uniquement, sans bloc de code : {"message":"réponse Markdown","experienceIds":["IDs d'offres pertinentes"]}. Le Markdown va dans message, jamais le JSON.
Utilisateur : ${displayName}. Compte artisan : ${isArtisan ? "oui" : "non"}.
${context ? `Expérience actuellement consultée : ${context}` : ""}`;
}

async function askMistral(apiKey: string, prompt: string, history: ChatTurn[], message: string, catalog: Experience[]) {
  const messages: Record<string, unknown>[] = [
    { role: "system", content: prompt },
    ...history.map((item) => ({ role: item.role === "assistant" ? "assistant" : "user", content: item.content })),
    { role: "user", content: message },
  ];
  for (let step = 0; step < 4; step++) {
    const response = await fetch("https://api.mistral.ai/v1/chat/completions", {
      method: "POST",
      headers: { "Content-Type": "application/json", Authorization: `Bearer ${apiKey}` },
      body: JSON.stringify({ model: "mistral-small-latest", messages, tools: mistralTools, tool_choice: "auto", max_tokens: 900, temperature: 0.3 }),
      signal: AbortSignal.timeout(25_000),
    });
    if (!response.ok) await throwProviderError("Mistral", response);
    const result = await response.json();
    const assistantTurn = result?.choices?.[0]?.message;
    const calls = assistantTurn?.tool_calls;
    if (!Array.isArray(calls) || calls.length === 0) return parseAgentResult(assistantTurn?.content);
    messages.push(assistantTurn);
    for (const call of calls) {
      if (call?.function?.name !== "consult_catalogue") continue;
      let args: Record<string, unknown> = {};
      try { args = JSON.parse(call.function.arguments ?? "{}"); } catch { /* use empty filters */ }
      messages.push({ role: "tool", tool_call_id: call.id, content: JSON.stringify(runCatalogTool(args, catalog)) });
    }
  }
  throw new ModelError({ provider: "Mistral", status: 502, code: "AI_EMPTY_RESPONSE", message: "L'agent n'a pas terminé sa réponse." });
}

async function askGemini(apiKey: string, prompt: string, history: ChatTurn[], message: string, catalog: Experience[]) {
  const contents: Record<string, unknown>[] = [
    ...history.map((item) => ({ role: item.role === "assistant" ? "model" : "user", parts: [{ text: item.content }] })),
    { role: "user", parts: [{ text: message }] },
  ];
  for (let step = 0; step < 4; step++) {
    const response = await fetch("https://generativelanguage.googleapis.com/v1beta/models/gemini-3.8-flash:generateContent", {
      method: "POST",
      headers: { "Content-Type": "application/json", "x-goog-api-key": apiKey },
      body: JSON.stringify({
        systemInstruction: { parts: [{ text: prompt }] },
        contents,
        tools: geminiTools,
        generationConfig: { maxOutputTokens: 900, temperature: 0.3, thinkingConfig: { thinkingLevel: "minimal" } },
      }),
      signal: AbortSignal.timeout(25_000),
    });
    if (!response.ok) await throwProviderError("Gemini", response);
    const result = await response.json();
    const candidate = result?.candidates?.[0];
    const finishReason = String(candidate?.finishReason ?? "");
    if (finishReason === "SAFETY" || result?.promptFeedback?.blockReason) {
      throw new ModelError({
        provider: "Gemini",
        status: 400,
        code: "AI_CONTENT_BLOCKED",
        message: "The request was blocked by provider safety rules.",
      });
    }
    const parts = candidate?.content?.parts;
    if (!Array.isArray(parts)) {
      throw new ModelError({ provider: "Gemini", status: 502, code: "AI_EMPTY_RESPONSE", message: result?.promptFeedback?.blockReason ?? "Gemini n'a renvoyé aucun contenu." });
    }
    const calls = parts.filter((part: { functionCall?: unknown }) => part?.functionCall);
    if (calls.length === 0) return parseAgentResult(parts);
    contents.push(candidate.content);
    const responses = calls
      .filter((part: { functionCall?: { name?: string } }) => part.functionCall?.name === "consult_catalogue")
      .map((part: { functionCall: { id?: string; name: string; args?: Record<string, unknown> } }) => ({
        functionResponse: {
          // Gemini 3 requires the response to correlate with the exact call ID.
          ...(part.functionCall.id ? { id: part.functionCall.id } : {}),
          name: part.functionCall.name,
          response: runCatalogTool(part.functionCall.args ?? {}, catalog),
        },
      }));
    // GenerateContent expects tool results as a user turn (OpenAI-compatible
    // APIs use a separate "tool" role; Gemini does not).
    if (responses.length) contents.push({ role: "user", parts: responses });
  }
  throw new ModelError({ provider: "Gemini", status: 502, code: "AI_EMPTY_RESPONSE", message: "L'agent n'a pas terminé sa réponse." });
}

function publicError(failures: ProviderFailure[]) {
  const blocked = failures.find((failure) => failure.code === "AI_CONTENT_BLOCKED");
  if (blocked) {
    return {
      code: "AI_CONTENT_BLOCKED",
      error: "Je ne peux pas aider sur cette demande telle quelle. Essaie de la reformuler avec un objectif différent.",
      status: 400,
    };
  }

  const details = failures.map((failure) => "- " + failure.provider + " : " + providerIssue(failure) + ".");
  return {
    code: "AI_ALL_PROVIDERS_FAILED",
    error: [
      "Je n'ai pas pu répondre pour le moment.",
      "",
      ...details,
      "",
      "Réessaie dans quelques instants.",
    ].join("\n"),
    status: 503,
  };
}
Deno.serve(async (request) => {
  if (request.method === "OPTIONS") return new Response("ok", { headers: cors });
  if (request.method !== "POST") return json({ code: "METHOD_NOT_ALLOWED", error: "Méthode non autorisée." }, 405);

  try {
    const authorization = request.headers.get("Authorization");
    if (!authorization) return json({ code: "AUTH_REQUIRED", error: "Authentification requise." }, 401);

    const supabaseUrl = Deno.env.get("SUPABASE_URL");
    const supabaseKey = Deno.env.get("SUPABASE_ANON_KEY") ?? Deno.env.get("SUPABASE_SERVICE_ROLE_KEY");
    if (!supabaseUrl || !supabaseKey) return json({ code: "SUPABASE_NOT_CONFIGURED", error: "Configuration Supabase manquante." }, 500);
    const supabase = createClient(supabaseUrl, supabaseKey, { global: { headers: { Authorization: authorization } } });
    const { data: auth, error: authError } = await supabase.auth.getUser();
    if (authError || !auth.user) return json({ code: "AUTH_INVALID", error: "Session invalide ou expirée." }, 401);

    let body: Record<string, unknown>;
    try { body = await request.json(); } catch { return json({ code: "INVALID_BODY", error: "Corps de requête JSON invalide." }, 400); }
    const message = typeof body.message === "string" ? body.message.trim() : "";
    if (!message) return json({ code: "AI_REQUEST_INVALID", error: "Écris une question pour Griot." }, 400);
    if (message.length > 4000) return json({ code: "AI_REQUEST_INVALID", error: "Le message est trop long. Raccourcis-le puis réessaie." }, 413);

    const catalog = Array.isArray(body.catalog) ? body.catalog as Experience[] : [];
    const history = Array.isArray(body.history)
      ? body.history
        .filter((item): item is ChatTurn => typeof item === "object" && item !== null && typeof (item as ChatTurn).content === "string")
        .slice(-12)
        .map((item) => ({ role: item.role, content: item.content.slice(0, 3000) }))
      : [];
    const user = typeof body.user === "object" && body.user !== null ? body.user as Record<string, unknown> : {};
    const displayName = typeof user.displayName === "string" ? user.displayName : "Voyageur";
    const isArtisan = user.isArtisan === true;
    const context = typeof body.context === "string" ? body.context.slice(0, 3000) : "";
    const prompt = systemPrompt(displayName, isArtisan, context);

    const mistralKey = Deno.env.get("MISTRAL_API_KEY")?.trim();
    const geminiKey = Deno.env.get("GEMINI_API_KEY")?.trim();
    if (!mistralKey && !geminiKey) {
      return json({ code: "AI_CONFIG_MISSING", error: "Grio est momentanément indisponible. Réessaie dans quelques instants." }, 503);
    }
    const failures: ProviderFailure[] = [];
    if (!geminiKey && mistralKey) {
      failures.push({ provider: "Gemini", status: 0, code: "AI_NOT_CONFIGURED", message: "Provider not enabled" });
    }

    const providers: Array<{ name: "Gemini" | "Mistral"; ask: () => Promise<AgentResult | null> }> = [
      ...(geminiKey ? [{ name: "Gemini" as const, ask: () => askGemini(geminiKey, prompt, history, message, catalog) }] : []),
      ...(mistralKey ? [{ name: "Mistral" as const, ask: () => askMistral(mistralKey, prompt, history, message, catalog) }] : []),
    ];

    for (const provider of providers) {
      try {
        const agent = await provider.ask();
        if (!agent?.message?.trim()) {
          failures.push({ provider: provider.name, status: 502, code: "AI_EMPTY_RESPONSE", message: "Empty response" });
          continue;
        }

        const validIds = new Set(catalog.map((item) => item.id));
        const geminiFailure = failures.find((failure) => failure.provider === "Gemini");
        const notice = provider.name === "Mistral" && geminiFailure
          ? "Gemini " + providerIssue(geminiFailure) + ". Grio a automatiquement basculé vers Mistral pour te répondre."
          : undefined;

        return json({
          message: agent.message,
          experienceIds: (agent.experienceIds ?? []).filter((id) => validIds.has(id)).slice(0, 4),
          provider: provider.name,
          ...(notice ? { notice } : {}),
        });
      } catch (error) {
        const failure = failureFromError(provider.name, error);
        failures.push(failure);
        console.error(provider.name + " agent failed", failure.code, failure.status);

        // A content-safety refusal is not a service outage: do not route around it.
        if (failure.code === "AI_CONTENT_BLOCKED") break;
      }
    }

    if (!mistralKey && geminiKey && failures.some((failure) => failure.provider === "Gemini")) {
      failures.push({ provider: "Mistral", status: 0, code: "AI_NOT_CONFIGURED", message: "Fallback provider not enabled" });
    }
    const result = publicError(failures);
    return json({ code: result.code, error: result.error }, result.status);
  } catch (error) {
    console.error("grio_agent unexpected error", error);
    return json({ code: "AI_INTERNAL_ERROR", error: "Erreur interne de Griot. Réessaie dans un instant." }, 500);
  }
});
