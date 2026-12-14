// Lyfe "quick-log": turns a messy food note into tidy food items.
// Example: "2 roti n half plate chana + chai" -> 3 items with estimated nutrition.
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
Use typical home/canteen portions when the amount is unclear.
Only include foods and drinks actually mentioned. If nothing is food, return no items.`;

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

Deno.serve(async (req) => {
  if (req.method === "OPTIONS") return new Response("ok", { headers: cors });
  try {
    const supabase = createClient(
      Deno.env.get("SUPABASE_URL")!,
      Deno.env.get("SUPABASE_ANON_KEY")!,
      { global: { headers: { Authorization: req.headers.get("Authorization") ?? "" } } },
    );
    const { data: { user } } = await supabase.auth.getUser();
    if (!user) return json({ error: "Please log in again." }, 401);

    const { text } = await req.json();
    if (typeof text !== "string" || !text.trim()) return json({ error: "Write a note first." }, 400);
    if (text.length > 1000) return json({ error: "That note is too long." }, 400);

    const key = Deno.env.get("GEMINI_API_KEY");
    if (!key) return json({ error: "Missing GEMINI_API_KEY." }, 500);
    const model = Deno.env.get("GEMINI_MODEL") ?? "gemini-3.8-flash";

    const res = await fetch(
      `https://generativelanguage.googleapis.com/v1beta/models/${model}:generateContent`,
      {
        method: "POST",
        headers: { "Content-Type": "application/json", "x-goog-api-key": key },
        body: JSON.stringify({
          systemInstruction: { parts: [{ text: PROMPT }] },
          contents: [{ role: "user", parts: [{ text }] }],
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
        tag: ["nourishing", "balanced", "treat"].includes(String(i.tag)) ? i.tag : null,
      }),
    );
    return json({ items });
  } catch (e) {
    console.error(e);
    return json({ error: "Couldn't read that note. Try writing it a bit differently." }, 500);
  }
});
