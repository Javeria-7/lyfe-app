// Lyfe "scan-label": reads a photo of a nutrition label with Gemini.
import { createClient } from "npm:@supabase/supabase-js@2";

const cors = {
  "Access-Control-Allow-Origin": "*",
  "Access-Control-Allow-Headers": "authorization, x-client-info, apikey, content-type",
  "Access-Control-Allow-Methods": "POST, OPTIONS",
};
const json = (body: unknown, status = 200) =>
  new Response(JSON.stringify(body), { status, headers: { ...cors, "Content-Type": "application/json" } });

const PROMPT = `Read this food package (nutrition label, front of pack or both).
Return the values for ONE serving as printed (if only per-100g is printed, use 100 g as the serving).
Use the brand + product name from the pack if visible (e.g. "Peek Freans Marie").
Also read, only if printed:
- pieces_per_serving: how many pieces (biscuits, rusks, slices, sweets) are in ONE serving,
- servings_per_pack: servings per pack/container,
- pieces_per_pack: pieces in the whole pack,
- pack_weight_g: net weight of the whole pack in grams,
- barcode: the digits under the barcode, if visible.
List any sweeteners named in the ingredients (e.g. sucralose, aspartame, stevia, acesulfame K)
and caffeine in mg if printed.
If the label is not readable, set readable to false. Never guess numbers that aren't printed: leave them out.`;

const SCHEMA = {
  type: "OBJECT",
  properties: {
    readable: { type: "BOOLEAN" },
    name: { type: "STRING" },
    serving_name: { type: "STRING" },
    serving_g: { type: "NUMBER" },
    kcal: { type: "NUMBER" },
    protein_g: { type: "NUMBER" },
    carbs_g: { type: "NUMBER" },
    sugar_g: { type: "NUMBER" },
    fiber_g: { type: "NUMBER" },
    sat_fat_g: { type: "NUMBER" },
    fat_g: { type: "NUMBER" },
    sodium_mg: { type: "NUMBER" },
    caffeine_mg: { type: "NUMBER" },
    sweeteners: { type: "ARRAY", items: { type: "STRING" } },
    pieces_per_serving: { type: "NUMBER" },
    servings_per_pack: { type: "NUMBER" },
    pieces_per_pack: { type: "NUMBER" },
    pack_weight_g: { type: "NUMBER" },
    barcode: { type: "STRING" },
  },
  required: ["readable"],
};

// Google's free models get busy (503/429). Retry, then try a lighter backup model.
async function geminiFetch(url: string, init: RequestInit): Promise<Response> {
  const backup = Deno.env.get("GEMINI_FALLBACK_MODEL") ?? "gemini-flash-lite-latest";
  const urls = [url, url.replace(/models\/[^:]+:/, `models/${backup}:`)];
  const tries = urls.flatMap((u) => [u, u]);
  let res!: Response;
  for (let i = 0; i < tries.length; i++) {
    res = await fetch(tries[i], init);
    if (res.status !== 503 && res.status !== 429) return res;
    if (i === tries.length - 1) return res; // give up: caller reports "busy"
    console.error("Gemini busy", res.status, await res.text());
    await new Promise((r) => setTimeout(r, 1500));
  }
  return res;
}

Deno.serve(async (req) => {
  if (req.method === "OPTIONS") return new Response("ok", { headers: { ...cors, "Access-Control-Allow-Headers": req.headers.get("Access-Control-Request-Headers") ?? cors["Access-Control-Allow-Headers"] } });
  try {
    const supabase = createClient(Deno.env.get("SUPABASE_URL")!, Deno.env.get("SUPABASE_ANON_KEY")!, {
      global: { headers: { Authorization: req.headers.get("Authorization") ?? "" } },
    });
    const { data: { user } } = await supabase.auth.getUser();
    if (!user) return json({ error: "Please log in again." }, 401);

    const { image_base64, mime } = await req.json();
    if (typeof image_base64 !== "string" || image_base64.length < 100) {
      return json({ error: "No photo received." }, 400);
    }
    if (image_base64.length > 7_000_000) return json({ error: "Photo is too big. Try again closer." }, 400);
    const mimeType = ["image/jpeg", "image/png", "image/webp"].includes(mime) ? mime : "image/jpeg";

    const key = Deno.env.get("GEMINI_API_KEY");
    if (!key) return json({ error: "Missing GEMINI_API_KEY." }, 500);
    const model = Deno.env.get("GEMINI_MODEL") ?? "gemini-3.8-flash";

    const res = await geminiFetch(`https://generativelanguage.googleapis.com/v1beta/models/${model}:generateContent`, {
      method: "POST",
      headers: { "Content-Type": "application/json", "x-goog-api-key": key },
      body: JSON.stringify({
        contents: [{
          role: "user",
          parts: [{ text: PROMPT }, { inline_data: { mime_type: mimeType, data: image_base64 } }],
        }],
        generationConfig: {
          temperature: 0.1,
          maxOutputTokens: 1024,
          responseMimeType: "application/json",
          responseSchema: SCHEMA,
        },
      }),
    });
    if (!res.ok) {
      console.error("Gemini error", res.status, await res.text());
      return json({ error: "AI is busy right now. Try again in a minute." }, 502);
    }
    const data = await res.json();
    const raw = (data?.candidates?.[0]?.content?.parts ?? []).map((p: { text?: string }) => p.text ?? "").join("");
    const label = JSON.parse(raw || '{"readable":false}');
    if (!label.readable) return json({ error: "Couldn't read the label. Try a clearer, closer photo." }, 422);
    return json({ label });
  } catch (e) {
    console.error(e);
    return json({ error: "Something went wrong reading the photo." }, 500);
  }
});
