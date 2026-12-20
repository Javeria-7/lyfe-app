import 'package:flutter_test/flutter_test.dart';
import 'package:lyfe_app/features/maintenance/maintenance.dart';
import 'package:lyfe_app/features/onboarding/nutrition_plan.dart';
import 'package:lyfe_app/features/onboarding/onboarding_data.dart';

OnboardingData _person({int? target}) => OnboardingData()
  ..sex = 'female'
  ..age = 22
  ..heightCm = 160
  ..weightKg = 60
  ..activity = 'light'
  ..goal = 'maintain'
  ..calorieTarget = target;

void main() {
  final start = DateTime(2026, 11, 1);
  List<DayIntake> eat(int days, double kcal) =>
      [for (var i = 0; i < days; i++) DayIntake(start.add(Duration(days: i)), kcal)];

  test('formula: 22 y, 160 cm, 60 kg, light activity', () {
    final f = formulaMaintenance(_person());
    expect(f.bmr, 1329); // 10*60 + 6.25*160 - 5*22 - 161
    expect(f.estimate, 1827); // × 1.375
    expect(f.low, lessThan(f.estimate));
  });

  test('flat weight on 2,000 a day means maintenance ≈ 2,000', () {
    final r = realMaintenance(
      days: eat(21, 2000),
      weighIns: [for (var i = 0; i < 21; i += 3) Weigh(start.add(Duration(days: i)), 60)],
      formulaEstimate: 1900,
    );
    expect(r.progress.ready, isTrue);
    expect(r.result!.kcal, 2000);
  });

  test('losing 0.5 kg a week on 2,000 means maintenance ≈ 2,550', () {
    final r = realMaintenance(
      days: eat(28, 2000),
      weighIns: [
        for (var i = 0; i <= 28; i += 2) Weigh(start.add(Duration(days: i)), 62 - 0.5 * i / 7)
      ],
      formulaEstimate: 2300,
    );
    expect(r.result!.kcal, closeTo(2550, 5));
    expect(r.result!.kgPerWeek, closeTo(-0.5, 0.01));
    expect(r.result!.confidence, 'high');
  });

  test('half-logged days are ignored and not enough data waits', () {
    final r = realMaintenance(
      days: [...eat(5, 1900), ...eat(10, 400)], // 400 kcal days look half-logged
      weighIns: [Weigh(start, 60), Weigh(start.add(const Duration(days: 3)), 60)],
      formulaEstimate: 1900,
    );
    expect(r.result, isNull);
    expect(r.progress.loggedDays, 5);
  });

  test('safe targets never go below the floor', () {
    final t = safeTargets(1300, 'female');
    expect(t.every((x) => x.kcal >= 1200), isTrue);
    expect(t.firstWhere((x) => x.key == 'maintain').kcal, 1300);
  });

  test('a chosen target drives the whole plan', () {
    final plan = computePlan(_person(target: 1700));
    expect(plan.calories, 1700);
    expect(computePlan(_person(target: 900)).calories, 1200); // floor still applies
  });
}
