import 'dart:math' as math;

import 'onboarding_data.dart';

/// Daily targets. Same formulas as the Python nutrition engine
/// (Mifflin-St Jeor + WHO limits), so app and backend agree.
class NutritionPlan {
  const NutritionPlan({
    required this.calories,
    required this.proteinG,
    required this.carbsG,
    required this.fatG,
    required this.fiberG,
    required this.sodiumLimitMg,
    required this.sugarLimitG,
    required this.satFatLimitG,
  });

  final int calories;
  final int proteinG;
  final int carbsG;
  final int fatG;
  final int fiberG;
  final int sodiumLimitMg;
  final int sugarLimitG;
  final int satFatLimitG;
}

const _activityFactor = {
  'sedentary': 1.2,
  'light': 1.375,
  'moderate': 1.55,
  'very_active': 1.9,
};

NutritionPlan computePlan(OnboardingData d) {
  final w = d.weightKg!, h = d.heightCm!, age = d.age!;
  final male = d.sex == 'male';

  // 1. Energy
  final base = 10 * w + 6.25 * h - 5 * age;
  final bmr = male ? base + 5 : base - 161;
  final tdee = bmr * (_activityFactor[d.activity] ?? 1.375);
  var calories = switch (d.goal) {
    'lose' => tdee * 0.85, // gentle 15% cut
    'gain' => tdee * 1.10,
    _ => tdee,
  };
  calories = math.max(calories, male ? 1500.0 : 1200.0); // safety floor

  // 2. Protein (g per kg)
  var perKg = 0.8;
  if (d.activity == 'moderate') perKg = 1.2;
  if (d.activity == 'very_active') perKg = 1.6;
  if (d.goal == 'lose') perKg = math.max(perKg, 1.2);
  if (d.goalDetail == 'build_muscle' || d.goalDetail == 'get_toned') {
    perKg = math.max(perKg, 1.6);
  }
  final protein = perKg * w;

  // 3. Fat 27% of energy, carbs = the rest (never under 130 g)
  final fat = calories * 0.27 / 9;
  final carbs = math.max((calories - protein * 4 - fat * 9) / 4, 130.0);

  // 4. Limits (WHO, stricter for some conditions)
  final c = d.conditions;
  final sodium = c.contains('hypertension') ? 1500 : 2000;
  final sugarPct = c.any({'type2_diabetes', 'prediabetes', 'pcos'}.contains) ? 5 : 10;
  final satPct = c.contains('high_cholesterol') ? 6 : 10;

  return NutritionPlan(
    calories: calories.round(),
    proteinG: protein.round(),
    carbsG: carbs.round(),
    fatG: fat.round(),
    fiberG: (14 * calories / 1000).round(),
    sodiumLimitMg: sodium,
    sugarLimitG: (calories * sugarPct / 100 / 4).round(),
    satFatLimitG: (calories * satPct / 100 / 9).round(),
  );
}

/// Daily water from drinks, in ml. NASEM's adequate intake for TOTAL water is
/// about 3.7 L (men) and 2.7 L (women); roughly 80% of that comes from drinks.
int waterTargetMl(String sex) => sex == 'male' ? 3000 : 2200;
