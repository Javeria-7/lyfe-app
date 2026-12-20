/// "My focus": skin, hair, colour, muscle, lean shape, bloating, energy.
/// Each focus says which daily checks matter, which foods help and when to see a doctor.
/// Food can SUPPORT these things; it is not a cure, so the wording stays honest.
class FocusArea {
  const FocusArea({
    required this.key,
    required this.emoji,
    required this.label,
    required this.checks,
    required this.helps,
    required this.foods,
    required this.doctor,
  });

  final String key;
  final String emoji;
  final String label;
  final List<String> checks; // keys of [dailyChecks]
  final String helps;
  final String foods;
  final String doctor;
}

const focusAreas = <FocusArea>[
  FocusArea(
    key: 'skin',
    emoji: '✨',
    label: 'clear, glowing skin',
    checks: ['water', 'vit_c', 'vit_a', 'zinc', 'protein', 'sugar', 'sleep'],
    helps: 'Skin is built from protein and needs vitamin C (for collagen), vitamin A and zinc. '
        'Water, 7–9 h sleep and fewer sugary drinks and sweets help many people. '
        'For some people, lots of milk or very sugary food goes with more breakouts: watch your own pattern.',
    foods: 'amrood, kinnow, mango, carrots, palak, eggs, daal, chanay, peanuts, fish, dahi',
    doctor: 'Painful, lasting or scarring acne, or sudden skin changes: see a dermatologist.',
  ),
  FocusArea(
    key: 'hair',
    emoji: '💇',
    label: 'strong hair, less hair fall',
    checks: ['protein', 'iron', 'zinc', 'b12', 'vit_d', 'calories'],
    helps: 'Hair needs enough protein, iron, zinc, B12 and vitamin D, and enough calories. '
        'Crash diets and big weight loss often cause hair fall 2–3 months later.',
    foods: 'eggs, chicken, fish, daal, chanay, dahi, milk, peanuts, palak, red meat (sometimes)',
    doctor: 'Sudden or heavy hair fall: ask a doctor about iron (ferritin), vitamin D, B12 and thyroid tests.',
  ),
  FocusArea(
    key: 'colour',
    emoji: '🌸',
    label: 'healthy colour (not pale), less tired',
    checks: ['iron', 'vit_c', 'b12', 'folate', 'sleep', 'water'],
    helps: 'Looking pale and tired can come from low iron, B12 or folate. Eat iron foods with lemon or fruit '
        '(vitamin C helps absorb iron) and keep chai/coffee about 1 hour away from those meals.',
    foods: 'daal, chanay, lobia, palak, eggs, red meat, khajoor + amrood/kinnow/lemon on the side',
    doctor: 'Pale + tired + short of breath or dizzy can mean anaemia (very common in Pakistan, '
        'especially in women). Please get a blood test (CBC, ferritin) before taking iron tablets.',
  ),
  FocusArea(
    key: 'muscle',
    emoji: '💪',
    label: 'muscle, strength, toned shape',
    checks: ['protein', 'calories', 'strength', 'sleep', 'steps'],
    helps: 'Muscle grows from strength training (2–4 times a week) + enough protein (about 1.6–2.2 g per kg) '
        '+ sleep. Toned = a bit more muscle and a bit less fat, so both training and food matter.',
    foods: 'eggs, chicken, fish, dahi, milk, daal, chanay, paneer, peanuts; spread protein over 3–4 meals',
    doctor: 'Pain in joints or chest during training: stop and get checked.',
  ),
  FocusArea(
    key: 'lean',
    emoji: '🔥',
    label: 'less fat, sharper face & body',
    checks: ['calories', 'protein', 'fiber', 'steps', 'sodium', 'water', 'sleep'],
    helps: 'Fat comes off with a steady small calorie deficit, high protein and daily walking. '
        'A "puffy" face is often water: lots of salt, little sleep or little water. Spot-reducing one area is a myth.',
    foods: 'chicken tikka, daal, chanay chaat, eggs, dahi, sabzi, fruit; fewer fried snacks and cold drinks',
    doctor: 'Losing weight without trying, or feeling weak and dizzy: see a doctor.',
  ),
  FocusArea(
    key: 'bloating',
    emoji: '🎈',
    label: 'less bloating',
    checks: ['bloating', 'water', 'sodium', 'fiber_steady'],
    helps: 'Common causes: eating fast, very salty food (water retention), fizzy drinks, chewing gum and '
        '"sugar-free" sweeteners, a sudden jump in fibre, beans/onions/cabbage for some people, and the days '
        'before a period. Eat slowly, increase fibre gradually, walk 10 minutes after meals.',
    foods: 'dahi, cooked sabzi, rice, bananas, ginger/saunf (fennel) tea; go easy on fizzy drinks',
    doctor: 'Bloating with weight loss, blood in stool, vomiting, strong pain, or lasting weeks: see a doctor.',
  ),
  FocusArea(
    key: 'energy',
    emoji: '⚡',
    label: 'energy & sharp focus',
    checks: ['sleep', 'water', 'iron', 'b12', 'caffeine', 'calories'],
    helps: 'Sleep, water and steady meals matter most. Low iron or B12 makes you tired. '
        'Too much caffeine or caffeine late in the day hurts sleep, and then focus.',
    foods: 'eggs, daal, oats, fruit, dahi, nuts; water before chai',
    doctor: 'Tired for weeks even with good sleep: a blood test (CBC, ferritin, B12, vitamin D, thyroid) helps.',
  ),
];

FocusArea focusByKey(String key) => focusAreas.firstWhere((f) => f.key == key);

/// Everything the daily checks need for today.
class FocusInputs {
  const FocusInputs({
    required this.totals,
    required this.targets,
    required this.proteinG,
    required this.proteinTarget,
    required this.kcal,
    required this.kcalTarget,
    required this.waterMl,
    required this.waterTarget,
    this.steps,
    required this.stepsGoal,
    this.sleepHours,
    this.bloating,
    required this.strengthThisWeek,
  });

  final Map<String, double> totals; // from sumLogs
  final Map<String, double> targets; // from dailyTargets
  final double proteinG, proteinTarget, kcal, kcalTarget;
  final int waterMl, waterTarget;
  final int? steps;
  final int stepsGoal;
  final double? sleepHours;
  final int? bloating; // 0 none .. 3 very
  final int strengthThisWeek;
}

class CheckResult {
  const CheckResult(this.key, this.label, this.done, this.detail);
  final String key;
  final String label;
  final bool done;
  final String detail;
}

String _r(double v) => v >= 100 ? v.round().toString() : v.toStringAsFixed(v >= 10 ? 0 : 1);

/// One daily check, e.g. "iron ≥ 80% of target".
CheckResult? runCheck(String key, FocusInputs i) {
  CheckResult reach(String nKey, String label, String unit, {double share = 0.8}) {
    final a = i.totals[nKey] ?? 0, t = i.targets[nKey] ?? 0;
    return CheckResult(key, label, t > 0 && a >= t * share, '${_r(a)} / ${_r(t)} $unit');
  }

  CheckResult under(String nKey, String label, String unit) {
    final a = i.totals[nKey] ?? 0, t = i.targets[nKey] ?? 0;
    return CheckResult(key, label, a <= t, '${_r(a)} / ${_r(t)} $unit (limit)');
  }

  switch (key) {
    case 'protein':
      return CheckResult(key, '💪 protein', i.proteinG >= i.proteinTarget * 0.9,
          '${i.proteinG.round()} / ${i.proteinTarget.round()} g');
    case 'calories':
      final ok = i.kcal >= i.kcalTarget * 0.85 && i.kcal <= i.kcalTarget * 1.1;
      return CheckResult(key, '🍽️ calories near target', ok, '${i.kcal.round()} / ${i.kcalTarget.round()} kcal');
    case 'water':
      return CheckResult(key, '💧 water', i.waterMl >= i.waterTarget, '${i.waterMl} / ${i.waterTarget} ml');
    case 'steps':
      return CheckResult(key, '👣 steps', (i.steps ?? 0) >= i.stepsGoal, '${i.steps ?? 0} / ${i.stepsGoal}');
    case 'sleep':
      return CheckResult(key, '😴 slept 7+ hours', (i.sleepHours ?? 0) >= 7,
          i.sleepHours == null ? 'not logged' : '${_r(i.sleepHours!)} h');
    case 'strength':
      return CheckResult(key, '🏋️ strength 3× this week', i.strengthThisWeek >= 3, '${i.strengthThisWeek} / 3 sessions');
    case 'bloating':
      return CheckResult(key, '🎈 no/little bloating', (i.bloating ?? 0) <= 1,
          i.bloating == null ? 'not logged' : const ['none', 'a little', 'a lot', 'very'][i.bloating!.clamp(0, 3)]);
    case 'fiber_steady':
      final a = i.totals['fiber_g'] ?? 0, t = i.targets['fiber_g'] ?? 25;
      return CheckResult(key, '🌾 fibre steady (not too low, not a sudden jump)', a >= t * 0.5 && a <= t * 1.3,
          '${_r(a)} / ${_r(t)} g');
    case 'fiber':
      return reach('fiber_g', '🌾 fibre', 'g');
    case 'iron':
      return reach('iron_mg', '🩸 iron', 'mg');
    case 'vit_c':
      return reach('vit_c_mg', '🍊 vitamin C', 'mg', share: 1);
    case 'vit_a':
      return reach('vit_a_mcg', '🥕 vitamin A', 'mcg');
    case 'zinc':
      return reach('zinc_mg', '🛡️ zinc', 'mg');
    case 'b12':
      return reach('b12_mcg', '🥚 vitamin B12', 'mcg', share: 1);
    case 'folate':
      return reach('folate_mcg', '🥬 folate', 'mcg');
    case 'vit_d':
      final a = i.totals['vit_d_mcg'] ?? 0;
      return CheckResult(key, '☀️ vitamin D (food or 15 min sun)', a >= (i.targets['vit_d_mcg'] ?? 15) * 0.5,
          '${_r(a)} mcg from food');
    case 'sugar':
      return under('sugar_g', '🍬 sugar under limit', 'g');
    case 'sodium':
      return under('sodium_mg', '🧂 salt under limit', 'mg');
    case 'caffeine':
      return under('caffeine_mg', '☕ caffeine under limit', 'mg');
  }
  return null;
}

/// The union of checks for all picked focus areas, in a stable order.
List<CheckResult> todayChecks(Set<String> focus, FocusInputs inputs) {
  final keys = <String>[];
  for (final f in focusAreas.where((f) => focus.contains(f.key))) {
    for (final k in f.checks) {
      if (!keys.contains(k)) keys.add(k);
    }
  }
  return [for (final k in keys) runCheck(k, inputs)].whereType<CheckResult>().toList();
}

/// Foods that show up more on bloated days than on calm days.
/// Needs at least 3 bloated days; it's a hint to test, not proof.
List<({String food, int bloatedDays})> bloatingSuspects({
  required Map<DateTime, int> bloatingByDay, // 0..3
  required Map<DateTime, Set<String>> foodsByDay,
}) {
  final bloated = {for (final e in bloatingByDay.entries) if (e.value >= 2) e.key};
  final calm = {for (final e in bloatingByDay.entries) if (e.value <= 1) e.key};
  if (bloated.length < 3 || calm.isEmpty) return [];
  final names = {for (final d in [...bloated, ...calm]) ...?foodsByDay[d]};
  final out = <({String food, int bloatedDays, double score})>[];
  for (final n in names) {
    final b = bloated.where((d) => foodsByDay[d]?.contains(n) ?? false).length;
    final c = calm.where((d) => foodsByDay[d]?.contains(n) ?? false).length;
    final score = b / bloated.length - c / calm.length;
    if (b >= 2 && score >= 0.3) out.add((food: n, bloatedDays: b, score: score));
  }
  out.sort((a, b) => b.score.compareTo(a.score));
  return [for (final o in out.take(3)) (food: o.food, bloatedDays: o.bloatedDays)];
}
