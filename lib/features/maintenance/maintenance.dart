import 'dart:math' as math;

import '../onboarding/onboarding_data.dart';

/// ~7,700 kcal is stored in 1 kg of body weight change (a standard estimate).
const kcalPerKg = 7700.0;

/// Never suggest eating below this (common clinical floors for adults).
int safeFloor(String sex) => sex == 'male' ? 1500 : 1200;

/// Step 1: maintenance from the formula (Mifflin-St Jeor × activity).
/// Real bodies differ by about ±10%, so we show a range.
({int bmr, int estimate, int low, int high}) formulaMaintenance(OnboardingData d) {
  final base = 10 * d.weightKg! + 6.25 * d.heightCm! - 5 * d.age!;
  final bmr = d.sex == 'male' ? base + 5 : base - 161;
  const factors = {'sedentary': 1.2, 'light': 1.375, 'moderate': 1.55, 'very_active': 1.9};
  final tdee = bmr * (factors[d.activity] ?? 1.375);
  return (
    bmr: bmr.round(),
    estimate: tdee.round(),
    low: (tdee * 0.9).round(),
    high: (tdee * 1.1).round(),
  );
}

/// One day of food: total kcal logged.
class DayIntake {
  const DayIntake(this.day, this.kcal);
  final DateTime day;
  final double kcal;
}

class Weigh {
  const Weigh(this.day, this.kg);
  final DateTime day;
  final double kg;
}

/// Step 2: your REAL maintenance from what you ate and how your weight moved.
/// If you ate 2,000 a day and your weight stayed flat, 2,000 is your maintenance.
/// If you lost 0.5 kg a week on 2,000, maintenance ≈ 2,000 + 550.
class RealMaintenance {
  const RealMaintenance({
    required this.kcal,
    required this.avgIntake,
    required this.kgPerWeek,
    required this.loggedDays,
    required this.weighIns,
    required this.windowDays,
    required this.confidence,
    required this.warning,
  });

  final int kcal;
  final int avgIntake;
  final double kgPerWeek;
  final int loggedDays;
  final int weighIns;
  final int windowDays;
  final String confidence; // 'low' | 'medium' | 'high'
  final String? warning;
}

/// What's still needed before the real number can be worked out.
class MaintenanceProgress {
  const MaintenanceProgress({required this.loggedDays, required this.weighIns, required this.spanDays});
  final int loggedDays;
  final int weighIns;
  final int spanDays;

  static const needDays = 10;
  static const needWeighIns = 4;
  static const needSpan = 14;

  bool get ready => loggedDays >= needDays && weighIns >= needWeighIns && spanDays >= needSpan;
  double get progress =>
      ((math.min(loggedDays / needDays, 1) + math.min(weighIns / needWeighIns, 1) +
              math.min(spanDays / needSpan, 1)) /
          3)
          .toDouble();
}

/// A day only counts if it looks fully logged (at least half the formula
/// estimate). Half-logged days would make maintenance look too low.
List<DayIntake> completeDays(List<DayIntake> days, int formulaEstimate) =>
    [for (final d in days) if (d.kcal >= formulaEstimate * 0.5) d];

/// Weight change per day from a straight line through all weigh-ins
/// (less jumpy than first-vs-last, which water weight can fool).
double slopeKgPerDay(List<Weigh> w) {
  final t0 = w.first.day;
  final xs = [for (final p in w) p.day.difference(t0).inHours / 24.0];
  final ys = [for (final p in w) p.kg];
  final mx = xs.reduce((a, b) => a + b) / xs.length;
  final my = ys.reduce((a, b) => a + b) / ys.length;
  var num = 0.0, den = 0.0;
  for (var i = 0; i < xs.length; i++) {
    num += (xs[i] - mx) * (ys[i] - my);
    den += (xs[i] - mx) * (xs[i] - mx);
  }
  return den == 0 ? 0 : num / den;
}

({MaintenanceProgress progress, RealMaintenance? result}) realMaintenance({
  required List<DayIntake> days,
  required List<Weigh> weighIns,
  required int formulaEstimate,
}) {
  final full = completeDays(days, formulaEstimate);
  final sorted = [...weighIns]..sort((a, b) => a.day.compareTo(b.day));
  final span = sorted.length < 2 ? 0 : sorted.last.day.difference(sorted.first.day).inDays;
  final progress = MaintenanceProgress(loggedDays: full.length, weighIns: sorted.length, spanDays: span);
  if (!progress.ready) return (progress: progress, result: null);

  final avgIntake = full.map((d) => d.kcal).reduce((a, b) => a + b) / full.length;
  final perDay = slopeKgPerDay(sorted);
  final maintenance = avgIntake - perDay * kcalPerKg;

  final coverage = full.length / math.max(span, 1);
  final confidence = (full.length >= 21 && sorted.length >= 8 && coverage >= 0.7)
      ? 'high'
      : (full.length >= 14 && sorted.length >= 6)
          ? 'medium'
          : 'low';

  String? warning;
  final diff = (maintenance - formulaEstimate) / formulaEstimate;
  if (diff < -0.3) {
    warning = 'This is much lower than expected. Usually that means some food or drinks '
        'were not logged (oil, chai, snacks, bites). Keep logging everything for a more accurate number.';
  } else if (diff > 0.3) {
    warning = 'This is much higher than expected. Check that portions were not over-estimated, '
        'or that you were very active these weeks.';
  } else if (coverage < 0.6) {
    warning = 'Some days were not logged, so this is a rough number. Logging more days makes it sharper.';
  }

  return (
    progress: progress,
    result: RealMaintenance(
      kcal: maintenance.round(),
      avgIntake: avgIntake.round(),
      kgPerWeek: perDay * 7,
      loggedDays: full.length,
      weighIns: sorted.length,
      windowDays: span,
      confidence: confidence,
      warning: warning,
    ),
  );
}

/// Safe daily calorie options built from a maintenance number.
List<({String key, String label, int kcal, String note})> safeTargets(int maintenance, String sex) {
  final floor = safeFloor(sex);
  int safe(double v) => math.max(v.round(), floor);
  return [
    (
      key: 'lose',
      label: 'lose fat, steady',
      kcal: safe(maintenance - math.min(500, maintenance * 0.2)),
      note: '≈ 0.3–0.5 kg a week. Keep protein high so you lose fat, not muscle.'
    ),
    (
      key: 'lose_gentle',
      label: 'lose fat, gentle',
      kcal: safe(maintenance * 0.9),
      note: 'Slower, easier to keep. Good with exams, Ramadan or busy weeks.'
    ),
    (
      key: 'maintain',
      label: 'stay the same / get toned',
      kcal: safe(maintenance.toDouble()),
      note: 'Same weight while you build strength and habits.'
    ),
    (
      key: 'gain',
      label: 'gain muscle, lean',
      kcal: safe(maintenance + math.min(300, maintenance * 0.1)),
      note: '≈ 0.25 kg a week with strength training. Less fat gain than a big surplus.'
    ),
  ];
}
