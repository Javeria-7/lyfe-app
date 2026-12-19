import '../onboarding/nutrition_plan.dart';

/// Every extra nutrient Lyfe tracks beyond calories and macros.
/// The same keys are column names in foods, my_foods and food_logs.
class Nutrient {
  const Nutrient(this.key, this.label, this.unit, this.emoji, this.tip, {this.isLimit = false});

  final String key;
  final String label;
  final String unit;
  final String emoji;
  final String tip; // how to boost it (targets) or keep it down (limits)
  final bool isLimit; // true = stay UNDER (sugar, sodium...), false = try to reach
}

const nutrients = <Nutrient>[
  // ---- keep under ----
  Nutrient('sugar_g', 'sugar', 'g', '🍬',
      'Mostly from sweets, mithai, cold drinks, juice, sweet lassi and chai with sugar. '
          'Try half the sugar in chai, water or lemon water instead of a cold drink, fruit instead of mithai. '
          'Sugar inside whole fruit, milk and dahi is not counted here.',
      isLimit: true),
  Nutrient('sodium_mg', 'sodium (salt)', 'mg', '🧂',
      'Mostly from instant noodles, chips, pakoray, fast food, achar and extra salt on top. '
          'Ask for less salt, skip the extra masala sachet, and drink water.',
      isLimit: true),
  Nutrient('sat_fat_g', 'saturated fat', 'g', '🧈',
      'Mostly from ghee, butter, fried food, nihari/paye fat and cheesy fast food. '
          'Use less ghee in tarka, choose grilled over fried, skim the oil off curries.',
      isLimit: true),
  Nutrient('caffeine_mg', 'caffeine', 'mg', '☕',
      'Chai, coffee, cola and energy drinks. Adults should stay under 400 mg a day '
          '(less if pregnant). Stop about 6 hours before sleep and wait about 1 hour after an iron-rich meal.',
      isLimit: true),
  // ---- try to reach ----
  Nutrient('fiber_g', 'fiber', 'g', '🌾',
      'Daal, chanay, lobia, whole-wheat roti, oats, guava, apple with skin, salad and sabzi.'),
  Nutrient('iron_mg', 'iron', 'mg', '🩸',
      'Daal, chanay, red meat, eggs, spinach (palak) and dates. Add lemon or a fruit with vitamin C to the same meal '
          'so your body absorbs more, and keep chai/coffee about 1 hour away from it.'),
  Nutrient('calcium_mg', 'calcium', 'mg', '🦴',
      'Milk, dahi, lassi, raita, paneer, cheese, sesame (til) and green leafy sabzi.'),
  Nutrient('vit_c_mg', 'vitamin C', 'mg', '🍊',
      'Guava (amrood), kinnow/orange, lemon, mango, tomato, capsicum and fruit chaat.'),
  Nutrient('potassium_mg', 'potassium', 'mg', '🍌',
      'Banana, potato with skin, daal, chanay, dates, coconut water, dahi and tomatoes.'),
  Nutrient('magnesium_mg', 'magnesium', 'mg', '🥜',
      'Nuts (almonds, peanuts), seeds, daal, chanay, whole-wheat roti, oats and dark chocolate.'),
  Nutrient('zinc_mg', 'zinc', 'mg', '🛡️',
      'Red meat, chicken, eggs, daal, chanay, nuts, seeds and dahi.'),
  Nutrient('vit_a_mcg', 'vitamin A', 'mcg', '🥕',
      'Carrots, mango, sweet potato, palak, pumpkin (kaddu), eggs and milk.'),
  Nutrient('vit_d_mcg', 'vitamin D', 'mcg', '☀️',
      'Hard to get from food: eggs, fish and fortified milk. Sunlight on arms and face helps your body make it. '
          'Many people in Pakistan are low, so ask a doctor about a blood test before taking supplements.'),
  Nutrient('b12_mcg', 'vitamin B12', 'mcg', '🥚',
      'Only in animal foods: eggs, milk, dahi, chicken, meat and fish. Vegetarians may need to ask a doctor about it.'),
  Nutrient('folate_mcg', 'folate', 'mcg', '🥬',
      'Daal, chanay, palak and other green leafy sabzi, peanuts, oranges and eggs.'),
];

Nutrient nutrientByKey(String key) => nutrients.firstWhere((n) => n.key == key);

List<String> get nutrientKeys => [for (final n in nutrients) n.key];

/// Age band column used by the tables below.
int _band(int age) => age < 19 ? 0 : age <= 30 ? 1 : age <= 50 ? 2 : age <= 70 ? 3 : 4;

// NIH / National Academies RDA or AI by age band: 14-18, 19-30, 31-50, 51-70, 71+.
// Re-check against ods.od.nih.gov before launch.
const _male = <String, List<double>>{
  'iron_mg': [11, 8, 8, 8, 8],
  'calcium_mg': [1300, 1000, 1000, 1000, 1200],
  'vit_c_mg': [75, 90, 90, 90, 90],
  'potassium_mg': [3000, 3400, 3400, 3400, 3400],
  'magnesium_mg': [410, 400, 420, 420, 420],
  'zinc_mg': [11, 11, 11, 11, 11],
  'vit_a_mcg': [900, 900, 900, 900, 900],
  'vit_d_mcg': [15, 15, 15, 15, 20],
  'b12_mcg': [2.4, 2.4, 2.4, 2.4, 2.4],
  'folate_mcg': [400, 400, 400, 400, 400],
};
const _female = <String, List<double>>{
  'iron_mg': [15, 18, 18, 8, 8],
  'calcium_mg': [1300, 1000, 1000, 1200, 1200],
  'vit_c_mg': [65, 75, 75, 75, 75],
  'potassium_mg': [2300, 2600, 2600, 2600, 2600],
  'magnesium_mg': [360, 310, 320, 320, 320],
  'zinc_mg': [9, 8, 8, 8, 8],
  'vit_a_mcg': [700, 700, 700, 700, 700],
  'vit_d_mcg': [15, 15, 15, 15, 20],
  'b12_mcg': [2.4, 2.4, 2.4, 2.4, 2.4],
  'folate_mcg': [400, 400, 400, 400, 400],
};

/// Daily target (or limit) for every nutrient, for this person.
Map<String, double> dailyTargets({required String sex, required int age, required NutritionPlan plan}) {
  final table = sex == 'male' ? _male : _female;
  final b = _band(age);
  return {
    'sugar_g': plan.sugarLimitG.toDouble(),
    'sodium_mg': plan.sodiumLimitMg.toDouble(),
    'sat_fat_g': plan.satFatLimitG.toDouble(),
    'caffeine_mg': age < 19 ? 100 : 400,
    'fiber_g': plan.fiberG.toDouble(),
    for (final e in table.entries) e.key: e.value[b],
  };
}

/// Adds up today's logs. Sugar from foods tagged "nourishing" (fruit, milk,
/// dahi, dates) is natural sugar, so it doesn't count toward the sugar limit.
Map<String, double> sumLogs(List<Map<String, dynamic>> logs) {
  final totals = {for (final k in nutrientKeys) k: 0.0};
  for (final row in logs) {
    for (final k in nutrientKeys) {
      if (k == 'sugar_g' && row['tag'] == 'nourishing') continue;
      totals[k] = totals[k]! + ((row[k] as num?)?.toDouble() ?? 0);
    }
  }
  return totals;
}

/// 0..1+ progress, and a friendly status word.
({double progress, String status}) statusFor(Nutrient n, double amount, double target) {
  final p = target <= 0 ? 0.0 : amount / target;
  if (n.isLimit) {
    return (progress: p, status: p > 1 ? 'over' : p > 0.8 ? 'close to limit' : 'fine');
  }
  return (progress: p, status: p >= 1 ? 'reached' : p >= 0.5 ? 'getting there' : 'low so far');
}
