// Lyfe "quick-log": turns a messy food note and/or a PHOTO of a meal into food items.
// Example: "2 roti n half plate chana + chai" -> 3 items with estimated nutrition.
// Example: photo of a KFC tray + "shared with 1 friend" -> items for HALF the tray.
import { createClient } from "npm:@supabase/supabase-js@2";

const cors = {
  "Access-Control-Allow-Origin": "*",
  "Access-Control-Allow-Headers": "authorization, x-client-info, apikey, content-type",
  "Access-Control-Allow-Methods": "POST, OPTIONS",
};
const json = (body: unknown, status = 200) =>
  new Response(JSON.stringify(body), {
    status,
    headers: { ...cors, "Content-Type": "application/json" },
  });

const PROMPT = `You turn a short, messy food note into a list of food items.
The user is in Pakistan: understand Roman Urdu and desi food names and portions
(roti, paratha, daal, chana, biryani, karahi, chai, doodh patti, samosa...).
For each item give: a clean name, the amount in plain words, an estimated weight
in grams, and estimated kcal, protein_g, carbs_g, fat_g and sodium_mg for THAT
amount, plus a tag: "nourishing", "balanced" or "treat".
Use typical home/canteen/restaurant portions when the amount is unclear.
Also estimate sugar_g (added/free sugar only), fiber_g, sat_fat_g and caffeine_mg.

If a PHOTO is given: identify every food and drink you can see and estimate the portion
from the plate, bowl, cup and utensil sizes. Use the note as extra context
(e.g. which restaurant, "shared with 2 people", "I ate half", "no sugar in chai")
and scale amounts to what THIS person ate.
Only include foods and drinks actually mentioned or visible. If nothing is food, return no items.`;

// Gemini must answer in exactly this JSON shape
const SCHEMA = {
  type: "OBJECT",
  properties: {
    items: {
      type: "ARRAY",
      items: {
        type: "OBJECT",
        properties: {
          name: { type: "STRING" },
          amount: { type: "STRING" },
          grams: { type: "NUMBER" },
          kcal: { type: "NUMBER" },
          protein_g: { type: "NUMBER" },
          carbs_g: { type: "NUMBER" },
          fat_g: { type: "NUMBER" },
          sodium_mg: { type: "NUMBER" },
          sugar_g: { type: "NUMBER" },
          fiber_g: { type: "NUMBER" },
          sat_fat_g: { type: "NUMBER" },
          caffeine_mg: { type: "NUMBER" },
          tag: { type: "STRING", enum: ["nourishing", "balanced", "treat"] },
        },
        required: ["name", "amount", "kcal"],
      },
    },
  },
  required: ["items"],
};

const clamp = (v: unknown, max: number) => {
  const n = Number(v);
  return Number.isFinite(n) ? Math.min(Math.max(n, 0), max) : null;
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
    const supabase = createClient(
      Deno.env.get("SUPABASE_URL")!,
      Deno.env.get("SUPABASE_ANON_KEY")!,
      { global: { headers: { Authorization: req.headers.get("Authorization") ?? "" } } },
    );
    const { data: { user } } = await supabase.auth.getUser();
    if (!user) return json({ error: "Please log in again." }, 401);

    const body = await req.json();
    const text = typeof body.text === "string" ? body.text.trim() : "";
    const image = typeof body.image_base64 === "string" && body.image_base64.length > 100 ? body.image_base64 : null;
    if (!text && !image) return json({ error: "Write a note or add a photo first." }, 400);
    if (text.length > 1000) return json({ error: "That note is too long." }, 400);
    if (image && image.length > 7_000_000) return json({ error: "Photo is too big. Try again." }, 400);
    const mimeType = ["image/jpeg", "image/png", "image/webp"].includes(body.mime) ? body.mime : "image/jpeg";
    const parts: Record<string, unknown>[] = [
      { text: text ? `Note: ${text}` : "No note. Use the photo only." },
    ];
    if (image) parts.push({ inline_data: { mime_type: mimeType, data: image } });

    const key = Deno.env.get("GEMINI_API_KEY");
    if (!key) return json({ error: "Missing GEMINI_API_KEY." }, 500);
    const model = Deno.env.get("GEMINI_MODEL") ?? "gemini-3.8-flash";

    const res = await geminiFetch(
      `https://generativelanguage.googleapis.com/v1beta/models/${model}:generateContent`,
      {
        method: "POST",
        headers: { "Content-Type": "application/json", "x-goog-api-key": key },
        body: JSON.stringify({
          systemInstruction: { parts: [{ text: PROMPT }] },
          contents: [{ role: "user", parts }],
          generationConfig: {
            temperature: 0.2,
            maxOutputTokens: 2048,
            responseMimeType: "application/json",
            responseSchema: SCHEMA,
          },
        }),
      },
    );
    if (!res.ok) {
      console.error("Gemini error", res.status, await res.text());
      return json({ error: "AI is busy right now. Your note is safe, try again soon." }, 502);
    }

    const data = await res.json();
    const raw = (data?.candidates?.[0]?.content?.parts ?? [])
      .map((p: { text?: string }) => p.text ?? "").join("");
    const parsed = JSON.parse(raw || '{"items":[]}');

    // Keep numbers sensible no matter what the AI said
    const items = (Array.isArray(parsed.items) ? parsed.items : []).slice(0, 15).map(
      (i: Record<string, unknown>) => ({
        name: String(i.name ?? "food").slice(0, 80),
        amount: String(i.amount ?? "").slice(0, 60),
        grams: clamp(i.grams, 3000),
        kcal: clamp(i.kcal, 4000) ?? 0,
        protein_g: clamp(i.protein_g, 300),
        carbs_g: clamp(i.carbs_g, 600),
        fat_g: clamp(i.fat_g, 300),
        sodium_mg: clamp(i.sodium_mg, 10000),
        sugar_g: clamp(i.sugar_g, 500),
        fiber_g: clamp(i.fiber_g, 100),
        sat_fat_g: clamp(i.sat_fat_g, 200),
        caffeine_mg: clamp(i.caffeine_mg, 1000),
        tag: ["nourishing", "balanced", "treat"].includes(String(i.tag)) ? i.tag : null,
      }),
    );
    return json({ items });
  } catch (e) {
    console.error(e);
    return json({ error: "Couldn't read that. Try a clearer photo or write it a bit differently." }, 500);
  }
});
