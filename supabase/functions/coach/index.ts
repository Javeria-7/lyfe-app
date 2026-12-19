// Lyfe AI meal coach: Supabase Edge Function named "coach".
// It checks who is logged in, reads their profile, and asks Gemini for advice.
// The Gemini key stays here on the server, never inside the app.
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

const SYSTEM = `You are Lyfe Coach, a friendly and practical food coach inside the Lyfe app,
for Gen Z men and women in Pakistan.

How to answer:
- Give 2-3 concrete food options that fit the user's calories left, protein left,
  budget, where they are, the time, their mood and their craving.
- Prefer foods common in Pakistan (roti, daal, chana, eggs, yogurt, fruit chaat,
  tikka, paratha, lassi...) and things they can actually get where they are
  (hostel tuck shop, office canteen, home, dhaba).
- Short and clear: about 120 words, bullet points, warm Gen Z tone. No guilt or
  shaming; treats are fine as part of the 80/20 idea.
- Reply in the same language the user writes in (English, Urdu or Roman Urdu).
- Calorie numbers are estimates: say "about".
- Tea/coffee: suggest waiting about an hour after an iron-rich meal, and avoid
  caffeine close to their sleep time.

Safety:
- Never diagnose, never give medicine or supplement doses, never suggest crash
  diets, skipping meals to "make up" for food, or eating far below their target.
- Respect their health conditions and foods they avoid.
- If they mention worrying symptoms (chest pain, fainting, very high or low blood
  sugar, months without a period) or signs of disordered eating, answer with care
  and suggest a doctor or someone they trust.`;

type Msg = { role: string; text: string };

Deno.serve(async (req) => {
  if (req.method === "OPTIONS") return new Response("ok", { headers: { ...cors, "Access-Control-Allow-Headers": req.headers.get("Access-Control-Request-Headers") ?? cors["Access-Control-Allow-Headers"] } });

  try {
    // 1. Who is asking? (uses the user's own login token)
    const supabase = createClient(
      Deno.env.get("SUPABASE_URL")!,
      Deno.env.get("SUPABASE_ANON_KEY")!,
      { global: { headers: { Authorization: req.headers.get("Authorization") ?? "" } } },
    );
    const { data: { user } } = await supabase.auth.getUser();
    if (!user) return json({ error: "Please log in again." }, 401);

    // 2. Check the request
    const body = await req.json();
    const messages: Msg[] = Array.isArray(body.messages) ? body.messages.slice(-12) : [];
    if (messages.length === 0) return json({ error: "Type a message first." }, 400);
    if (messages.some((m) => typeof m.text !== "string" || m.text.length > 1500)) {
      return json({ error: "That message is too long." }, 400);
    }

    // 3. What we know about them (row-level security = only their own row)
    const { data: profile } = await supabase
      .from("profiles")
      .select("sex, age, goal, goal_detail, role, eat_place, food_budget, wake_time, sleep_time, conditions, avoid_foods, cycle_sync")
      .eq("id", user.id)
      .single();

    const context = [
      `User profile: ${JSON.stringify(profile ?? {})}`,
      `Today so far: ${JSON.stringify(body.today ?? {})}`,
      `Right now: ${JSON.stringify(body.now ?? {})}`,
    ].join("\n");

    // 4. Ask Gemini
    const key = Deno.env.get("GEMINI_API_KEY");
    if (!key) return json({ error: "The coach isn't set up yet (missing GEMINI_API_KEY)." }, 500);
    const model = Deno.env.get("GEMINI_MODEL") ?? "gemini-3.8-flash";

    // Google's free models get busy (503/429). Retry, then try a lighter backup model.
    const payload = JSON.stringify({
      systemInstruction: { parts: [{ text: `${SYSTEM}\n\n${context}` }] },
      contents: messages.map((m) => ({
        role: m.role === "coach" ? "model" : "user",
        parts: [{ text: m.text }],
      })),
      generationConfig: { temperature: 0.7, maxOutputTokens: 1024 },
    });
    const models = [model, Deno.env.get("GEMINI_FALLBACK_MODEL") ?? "gemini-flash-lite-latest"];
    let res: Response | null = null;
    let lastError = "";
    for (const m of models) {
      for (let attempt = 0; attempt < 2; attempt++) {
        res = await fetch(`https://generativelanguage.googleapis.com/v1beta/models/${m}:generateContent`, {
          method: "POST",
          headers: { "Content-Type": "application/json", "x-goog-api-key": key },
          body: payload,
        });
        if (res.ok) break;
        lastError = `${m} ${res.status} ${await res.text()}`;
        if (res.status !== 503 && res.status !== 429) break;
        console.error("Gemini busy", lastError);
        await new Promise((r) => setTimeout(r, 1500 * (attempt + 1)));
      }
      if (res!.ok) break;
    }

    if (!res || !res.ok) {
      console.error("Gemini error", lastError);
      return json({ error: "The coach is busy right now. Try again in a minute." }, 502);
    }
    const data = await res.json();
    const reply = (data?.candidates?.[0]?.content?.parts ?? [])
      .map((p: { text?: string }) => p.text ?? "")
      .join("")
      .trim();
    if (!reply) return json({ error: "No answer this time. Try asking again." }, 502);

    return json({ reply });
  } catch (e) {
    console.error(e);
    return json({ error: "Something went wrong. Try again." }, 500);
  }
});
