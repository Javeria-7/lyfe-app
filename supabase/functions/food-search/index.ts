// Lyfe "food-search": looks foods up in trusted databases instead of guessing.
//   { query: "boiled egg" }   -> USDA FoodData Central (public domain, CC0)
//   { barcode: "8961014..." } -> Open Food Facts (ODbL: show "data from Open Food Facts")
// Every food comes back per 100 g with the same keys Lyfe uses everywhere.
import { createClient } from "npm:@supabase/supabase-js@2";

const cors = {
  "Access-Control-Allow-Origin": "*",
  "Access-Control-Allow-Headers": "authorization, x-client-info, apikey, content-type",
  "Access-Control-Allow-Methods": "POST, OPTIONS",
};
const json = (body: unknown, status = 200) =>
  new Response(JSON.stringify(body), { status, headers: { ...cors, "Content-Type": "application/json" } });

// USDA nutrient id -> Lyfe column (values are per 100 g)
const USDA: Record<number, string> = {
  1003: "protein_g", 1005: "carbs_g", 1004: "fat_g", 1093: "sodium_mg",
  2000: "sugar_g", 1079: "fiber_g", 1258: "sat_fat_g", 1089: "iron_mg", 1087: "calcium_mg",
  1162: "vit_c_mg", 1092: "potassium_mg", 1090: "magnesium_mg", 1095: "zinc_mg",
  1106: "vit_a_mcg", 1114: "vit_d_mcg", 1178: "b12_mcg", 1177: "folate_mcg", 1057: "caffeine_mg",
};
const ENERGY_IDS = [1008, 2047, 2048]; // kcal, in order of preference

type Nutrient = { nutrientId: number; value: number; unitName?: string };
type UsdaFood = {
  fdcId: number;
  description: string;
  dataType: string;
  foodNutrients?: Nutrient[];
  foodMeasures?: { disseminationText?: string; gramWeight?: number }[];
};

const round = (v: number) => Math.round(v * 100) / 100;
const tidyName = (s: string) => s.charAt(0).toUpperCase() + s.slice(1).toLowerCase();

function fromUsda(f: UsdaFood) {
  const per100: Record<string, number> = {};
  for (const n of f.foodNutrients ?? []) {
    const key = USDA[n.nutrientId];
    if (key && typeof n.value === "number") per100[key] = round(n.value);
  }
  for (const id of ENERGY_IDS) {
    const e = (f.foodNutrients ?? []).find((n) => n.nutrientId === id && (n.unitName ?? "KCAL").toUpperCase() === "KCAL");
    if (e) { per100.kcal = round(e.value); break; }
  }
  if (per100.kcal === undefined) return null;
  const measure = (f.foodMeasures ?? []).find((m) =>
    (m.gramWeight ?? 0) > 0 && m.disseminationText && !/quantity not specified/i.test(m.disseminationText));
  return {
    id: `usda:${f.fdcId}`,
    source: "usda",
    name: tidyName(f.description),
    serving_name: measure ? measure.disseminationText : "100 g",
    serving_g: measure ? round(measure.gramWeight!) : 100,
    ...per100,
  };
}

async function searchUsda(query: string) {
  const key = Deno.env.get("USDA_API_KEY");
  if (!key) throw new Error("Missing USDA_API_KEY");
  const res = await fetch(`https://api.nal.usda.gov/fdc/v1/foods/search?api_key=${encodeURIComponent(key)}`, {
    method: "POST",
    headers: { "Content-Type": "application/json" },
    body: JSON.stringify({
      query,
      // generic foods only (not US supermarket brands)
      dataType: ["Foundation", "SR Legacy", "Survey (FNDDS)"],
      pageSize: 12,
    }),
  });
  if (!res.ok) throw new Error(`USDA ${res.status} ${await res.text()}`);
  const data = await res.json();
  return ((data.foods ?? []) as UsdaFood[]).map(fromUsda).filter((f) => f !== null);
}

async function lookupBarcode(barcode: string) {
  const fields = "product_name,brands,quantity,serving_size,serving_quantity,product_quantity,nutriments";
  const res = await fetch(`https://world.openfoodfacts.org/api/v2/product/${barcode}.json?fields=${fields}`, {
    headers: { "User-Agent": "Lyfe/1.0 (https://lyfe-javeria.netlify.app)" },
  });
  if (res.status === 404) return null;
  if (!res.ok) throw new Error(`OFF ${res.status}`);
  const data = await res.json();
  const p = data?.product;
  if (data?.status !== 1 || !p) return null;
  const n = p.nutriments ?? {};
  const num = (v: unknown) => (typeof v === "number" ? v : typeof v === "string" && v.trim() !== "" ? Number(v) : NaN);
  let kcal = num(n["energy-kcal_100g"]);
  if (isNaN(kcal)) kcal = num(n["energy_100g"]) / 4.184; // kJ -> kcal
  if (isNaN(kcal)) return null;
  const pick = (k: string, factor = 1) => {
    const v = num(n[k]);
    return isNaN(v) ? undefined : round(v * factor);
  };
  const servingG = num(p.serving_quantity);
  const packG = num(p.product_quantity);
  const name = [p.brands?.split(",")[0]?.trim(), p.product_name].filter(Boolean).join(" ") || "Packaged food";
  return {
    id: `off:${barcode}`,
    source: "off",
    barcode,
    name,
    serving_name: !isNaN(servingG) && servingG > 0 ? (p.serving_size || `${servingG} g`) : "100 g",
    serving_g: !isNaN(servingG) && servingG > 0 ? round(servingG) : 100,
    servings_per_pack: !isNaN(servingG) && servingG > 0 && !isNaN(packG) && packG > 0 ? round(packG / servingG) : undefined,
    kcal: round(kcal),
    protein_g: pick("proteins_100g"),
    carbs_g: pick("carbohydrates_100g"),
    fat_g: pick("fat_100g"),
    sugar_g: pick("sugars_100g"),
    fiber_g: pick("fiber_100g"),
    sat_fat_g: pick("saturated-fat_100g"),
    sodium_mg: pick("sodium_100g", 1000), // OFF stores sodium in grams
  };
}

Deno.serve(async (req) => {
  if (req.method === "OPTIONS") {
    return new Response("ok", {
      headers: {
        ...cors,
        "Access-Control-Allow-Headers": req.headers.get("Access-Control-Request-Headers") ?? cors["Access-Control-Allow-Headers"],
      },
    });
  }
  try {
    const supabase = createClient(Deno.env.get("SUPABASE_URL")!, Deno.env.get("SUPABASE_ANON_KEY")!, {
      global: { headers: { Authorization: req.headers.get("Authorization") ?? "" } },
    });
    const { data: { user } } = await supabase.auth.getUser();
    if (!user) return json({ error: "Please log in again." }, 401);

    const body = await req.json();
    if (typeof body.barcode === "string") {
      const code = body.barcode.replace(/\D/g, "");
      if (code.length < 6 || code.length > 14) return json({ error: "That barcode doesn't look right." }, 400);
      const food = await lookupBarcode(code);
      return json({ foods: food ? [food] : [] });
    }
    const query = typeof body.query === "string" ? body.query.trim() : "";
    if (query.length < 2 || query.length > 80) return json({ foods: [] });
    return json({ foods: await searchUsda(query) });
  } catch (e) {
    console.error(e);
    const missingKey = String(e).includes("USDA_API_KEY");
    return json({ error: missingKey ? "Online food search isn't set up yet." : "Online food search is busy. Try again." }, 502);
  }
});
