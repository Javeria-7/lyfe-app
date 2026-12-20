import 'dart:math' as math;

import 'onboarding_data.dart';

/// Daily targets: Mifflin-St Jeor energy, goal-based adjustments and macro
/// ranges from published guidelines (see [goalModes] and [macroStyles]).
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
    this.mode = 'maintain',
    this.style = 'balanced',
    this.proteinPerKg = 0.8,
  });

  final int calories;
  final int proteinG;
  final int carbsG;
  final int fatG;
  final int fiberG;
  final int sodiumLimitMg;
  final int sugarLimitG;
  final int satFatLimitG;
  final String mode; // cut | recomp | lean_bulk | gain | maintain
  final String style; // balanced | high_protein | lower_carb | performance
  final double proteinPerKg;

  int get carbsPct => calories == 0 ? 0 : (carbsG * 4 * 100 / calories).round();
  int get proteinPct => calories == 0 ? 0 : (proteinG * 4 * 100 / calories).round();
  int get fatPct => calories == 0 ? 0 : (fatG * 9 * 100 / calories).round();
}

/// What each goal does to calories and protein. Evidence in [evidence].
class GoalMode {
  const GoalMode(this.key, this.label, this.kcalFactor, this.proteinPerKg, this.rate, this.why);
  final String key;
  final String label;
  final double kcalFactor; // × maintenance
  final double proteinPerKg;
  final String rate;
  final String why;
}

const goalModes = <String, GoalMode>{
  'cut': GoalMode('cut', 'fat loss', 0.85, 1.8, 'about 0.5–1% of body weight a week',
      'A moderate deficit (~15%) with higher protein and strength training helps keep muscle while fat comes off.'),
  'recomp': GoalMode('recomp', 'lose fat + build muscle (recomposition)', 0.95, 2.0,
      'weight stays about the same; waist goes down, strength goes up',
      'Eating near maintenance with high protein and regular strength training lets many people, '
          'especially beginners, lose fat and gain muscle at the same time.'),
  'lean_bulk': GoalMode('lean_bulk', 'build muscle (lean bulk)', 1.08, 1.8,
      'about 0.25–0.5% of body weight a week',
      'A small surplus (~5–10%) gives muscle what it needs to grow with less fat gain than a big surplus.'),
  'gain': GoalMode('gain', 'healthy weight gain', 1.12, 1.4, 'about 0.25–0.5 kg a week',
      'For people who are underweight or struggle to eat enough: a steady surplus from real meals and snacks.'),
  'maintain': GoalMode('maintain', 'maintain', 1.0, 0, 'weight stays about the same',
      'Eat at maintenance and focus on food quality, energy and habits.'),
};

/// Every goal a person can pick (they can pick several).
const goalChoices = <(String, String)>[
  ('lose_fat', 'lose fat'),
  ('build_muscle', 'build muscle'),
  ('recomp', 'lose fat + build muscle'),
  ('get_toned', 'get toned'),
  ('gain_weight', 'gain weight'),
  ('eat_better', 'eat better'),
  ('more_energy', 'more energy'),
  ('stay', 'stay as I am'),
];

/// Turns several picked goals into one plan, e.g. "lose fat + build muscle" = recomposition.
String resolveMode(Set<String> goals) {
  final wantsFatLoss = goals.contains('lose_fat');
  final wantsMuscle = goals.contains('build_muscle') || goals.contains('get_toned');
  if (goals.contains('recomp') || (wantsFatLoss && wantsMuscle)) return 'recomp';
  if (wantsFatLoss) return 'cut';
  if (goals.contains('gain_weight')) return 'gain';
  if (goals.contains('build_muscle')) return 'lean_bulk';
  if (goals.contains('get_toned')) return 'recomp';
  return 'maintain';
}

/// How the calories are split. Everything stays inside the adult AMDR
/// (carbs 45–65%, fat 20–35%, protein 10–35%) except "lower carb", which
/// goes a bit under 45% carbs but never under the 130 g RDA.
class MacroStyle {
  const MacroStyle(this.key, this.label, this.fatPct, this.summary);
  final String key;
  final String label;
  final double fatPct;
  final String summary;
}

const macroStyles = <String, MacroStyle>{
  'balanced': MacroStyle('balanced', 'balanced', 0.28,
      'Middle of the official ranges. Works for most people and is easiest with desi food.'),
  'high_protein': MacroStyle('high_protein', 'higher protein', 0.25,
      'Extra protein for fullness and muscle. Great for fat loss, recomp and toning.'),
  'lower_carb': MacroStyle('lower_carb', 'lower carb', 0.35,
      'Fewer carbs, more healthy fats. Can help blood sugar (diabetes, prediabetes, PCOS). Keep fibre high.'),
  'performance': MacroStyle('performance', 'performance (more carbs)', 0.22,
      'Carbs set by how hard you train (g per kg), for energy in the gym, sports and long workouts.'),
};

/// The style Lyfe suggests for this person, with the reason.
({String style, String reason}) recommendStyle(OnboardingData d, String mode) {
  if (d.conditions.any({'type2_diabetes', 'prediabetes', 'pcos'}.contains)) {
    return (
      style: 'lower_carb',
      reason: 'You mentioned blood-sugar related health (diabetes / prediabetes / PCOS). '
          'Lower, high-fibre carbs often help. Please confirm with your doctor.'
    );
  }
  if (d.activity == 'very_active') {
    return (
      style: 'performance',
      reason: 'You train a lot. Sports guidelines suggest more carbs so you have energy and recover well.'
    );
  }
  if (mode == 'cut' || mode == 'recomp' || mode == 'lean_bulk') {
    return (
      style: 'high_protein',
      reason: 'For your goal, protein around 1.6–2.2 g per kg has the strongest research support.'
    );
  }
  return (style: 'balanced', reason: 'Nothing special needed: the middle of the official ranges suits you.');
}

const _activityFactor = {
  'sedentary': 1.2,
  'light': 1.375,
  'moderate': 1.55,
  'very_active': 1.9,
};

const _proteinByActivity = {'sedentary': 0.8, 'light': 1.0, 'moderate': 1.2, 'very_active': 1.6};
const _carbsPerKgByActivity = {'sedentary': 3.0, 'light': 4.0, 'moderate': 5.0, 'very_active': 6.0};

NutritionPlan computePlan(OnboardingData d) {
  final w = d.weightKg!, h = d.heightCm!, age = d.age!;
  final male = d.sex == 'male';
  final mode = resolveMode(d.allGoals);
  final g = goalModes[mode]!;

  // 1. Energy
  final base = 10 * w + 6.25 * h - 5 * age;
  final bmr = male ? base + 5 : base - 161;
  final tdee = bmr * (_activityFactor[d.activity] ?? 1.375);
  var calories = tdee * g.kcalFactor;
  // The person's own target (e.g. from their real maintenance) wins over the formula.
  if (d.calorieTarget != null) calories = d.calorieTarget!.toDouble();
  calories = math.max(calories, male ? 1500.0 : 1200.0); // safety floor

  // 2. Protein (g per kg). For high BMI, use the weight at BMI 25 so protein isn't inflated.
  final style = d.macroStyle == 'auto' || !macroStyles.containsKey(d.macroStyle)
      ? recommendStyle(d, mode).style
      : d.macroStyle;
  final bmi = w / math.pow(h / 100, 2);
  final refWeight = bmi >= 30 ? 25 * math.pow(h / 100, 2).toDouble() : w;
  var perKg = math.max(g.proteinPerKg, _proteinByActivity[d.activity] ?? 0.8);
  if (style == 'high_protein') perKg = math.min(perKg + 0.3, 2.4);
  var protein = perKg * refWeight;
  protein = math.min(protein, calories * 0.35 / 4); // AMDR max 35%

  // 3. Fat and carbs
  double fat, carbs;
  if (style == 'performance') {
    carbs = (_carbsPerKgByActivity[d.activity] ?? 4.0) * w;
    fat = (calories - protein * 4 - carbs * 4) / 9;
    if (fat < calories * 0.20 / 9) {
      // keep at least 20% fat; trim carbs instead
      fat = calories * 0.20 / 9;
      carbs = (calories - protein * 4 - fat * 9) / 4;
    } else if (fat > calories * 0.35 / 9) {
      // big eaters: keep fat ≤ 35% and give the rest to carbs
      fat = calories * 0.35 / 9;
      carbs = (calories - protein * 4 - fat * 9) / 4;
    }
  } else {
    fat = calories * macroStyles[style]!.fatPct / 9;
    carbs = (calories - protein * 4 - fat * 9) / 4;
  }
  if (carbs < 130) {
    // never under the 130 g RDA: take it from fat, but keep fat ≥ 20%
    carbs = 130;
    fat = math.max((calories - protein * 4 - carbs * 4) / 9, calories * 0.20 / 9);
  }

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
    mode: mode,
    style: style,
    proteinPerKg: perKg,
  );
}

/// Daily water from drinks, in ml. NASEM's adequate intake for TOTAL water is
/// about 3.7 L (men) and 2.7 L (women); roughly 80% of that comes from drinks.
int waterTargetMl(String sex) => sex == 'male' ? 3000 : 2200;

/// Where the numbers come from (shown in the app).
const evidence = <(String, String)>[
  ('Carbs 45–65%, fat 20–35%, protein 10–35% of calories',
      'Acceptable Macronutrient Distribution Ranges, US National Academies (IOM)'),
  ('Protein ~1.6 g/kg for muscle gain with strength training',
      'Morton et al. 2018 meta-analysis (Br J Sports Med); Nunes et al. 2022 meta-analysis'),
  ('Higher protein while in a deficit',
      'Helms et al. 2014 review; ISSN position stand on diets and body composition (2017)'),
  ('Lean bulk: gain ~0.25–0.5% of body weight a week',
      'Iraki, Fitschen, Espinar & Helms 2019 review (Sports)'),
  ('Carbs 3–5 g/kg for light training, 5–7 g/kg for ~1 h a day',
      'Academy of Nutrition & Dietetics, Dietitians of Canada & ACSM joint position (2016)'),
  ('Free sugar under 10% of calories; sodium under 2,000 mg', 'World Health Organization'),
  ('Recomposition: high protein + strength training near maintenance',
      'Barakat et al. 2020 review (Strength & Conditioning Journal)'),
];
