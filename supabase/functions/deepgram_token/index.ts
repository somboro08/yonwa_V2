import { createClient } from "https://esm.sh/@supabase/supabase-js@2";

const headers = {
  "Access-Control-Allow-Origin": "*",
  "Access-Control-Allow-Headers": "authorization, x-client-info, apikey, content-type",
  "Access-Control-Allow-Methods": "POST, OPTIONS",
};

function json(body: Record<string, unknown>, status = 200) {
  return new Response(JSON.stringify(body), { status, headers: { ...headers, "Content-Type": "application/json" } });
}

Deno.serve(async (request) => {
  if (request.method === "OPTIONS") return new Response("ok", { headers });
  if (request.method !== "POST") return json({ error: "Method not allowed" }, 405);

  const authorization = request.headers.get("Authorization");
  const supabaseUrl = Deno.env.get("SUPABASE_URL");
  const supabaseAnonKey = Deno.env.get("SUPABASE_ANON_KEY");
  const deepgramKey = Deno.env.get("DEEPGRAM_API_KEY");
  if (!authorization || !supabaseUrl || !supabaseAnonKey) return json({ error: "Unauthorized" }, 401);
  if (!deepgramKey) return json({ error: "Voice service is not configured" }, 503);

  const supabase = createClient(supabaseUrl, supabaseAnonKey, { global: { headers: { Authorization: authorization } } });
  const { data: { user }, error } = await supabase.auth.getUser();
  if (error || !user) return json({ error: "Invalid session" }, 401);

  try {
    const response = await fetch("https://api.deepgram.com/v1/auth/grant", {
      method: "POST",
      headers: { Authorization: `Token ${deepgramKey}`, "Content-Type": "application/json" },
      body: JSON.stringify({ ttl_seconds: 60 }),
    });
    if (!response.ok) {
      console.error("Deepgram token request failed", response.status);
      return json({ error: "Voice service is unavailable" }, 502);
    }
    const result = await response.json();
    if (typeof result.access_token !== "string") return json({ error: "Voice service returned an invalid token" }, 502);
    return json({ access_token: result.access_token, expires_in: result.expires_in });
  } catch (error) {
    console.error("Deepgram token request failed", error);
    return json({ error: "Voice service is unavailable" }, 502);
  }
});
