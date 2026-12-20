import 'package:flutter_test/flutter_test.dart';
import 'package:lyfe_app/features/onboarding/nutrition_plan.dart';
import 'package:lyfe_app/features/onboarding/onboarding_data.dart';

OnboardingData person({
  String sex = 'male',
  int age = 24,
  double height = 178,
  double weight = 78,
  String activity = 'moderate',
  Set<String> goals = const {'build_muscle'},
  String style = 'auto',
}) {
  final d = OnboardingData()
    ..sex = sex
    ..age = age
    ..heightCm = height
    ..weightKg = weight
    ..activity = activity
    ..macroStyle = style;
  d.goals.addAll(goals);
  return d;
}

void main() {
  test('gym guy building muscle: small surplus, high protein', () {
    final p = computePlan(person());
    expect(p.mode, 'lean_bulk');
    expect(p.style, 'high_protein');
    expect(p.calories, 2976); // maintenance 2755 × 1.08
    expect(p.proteinG, 164); // 2.1 g/kg
    expect(p.fatG, 83);
    expect(p.carbsG, 394);
  });

  test('lose fat + build muscle together = recomposition', () {
    final p = computePlan(person(
        sex: 'female', age: 22, height: 160, weight: 60, activity: 'light',
        goals: {'lose_fat', 'build_muscle'}));
    expect(p.mode, 'recomp');
    expect(p.calories, 1736); // ~5% under maintenance
    expect(p.proteinG, 138); // 2.3 g/kg
  });

  test('PCOS gets lower carb but never under 130 g', () {
    final d = person(sex: 'female', age: 25, height: 160, weight: 70, activity: 'light', goals: {'lose_fat'})
      ..conditions.add('pcos');
    final p = computePlan(d);
    expect(p.style, 'lower_carb');
    expect(p.carbsG, greaterThanOrEqualTo(130));
    expect(p.sugarLimitG, (p.calories * 0.05 / 4).round()); // 5% sugar
  });

  test('very active: carbs by g/kg and fat kept within 20–35%', () {
    final p = computePlan(person(age: 22, height: 175, weight: 70, activity: 'very_active'));
    expect(p.style, 'performance');
    expect(p.fatPct, inInclusiveRange(20, 35));
    expect(p.carbsG, 437);
  });

  test('high BMI uses a reference weight so protein is not inflated', () {
    final p = computePlan(person(
        sex: 'female', age: 30, height: 160, weight: 100, activity: 'sedentary', goals: {'lose_fat'}));
    expect(p.proteinG, 134); // 2.1 g/kg × 64 kg (BMI 25 weight), not × 100 kg
  });

  test('weight loss never goes below the safety floor', () {
    final p = computePlan(person(
        sex: 'female', age: 60, height: 145, weight: 40, activity: 'sedentary', goals: {'lose_fat'}));
    expect(p.calories, greaterThanOrEqualTo(1200));
  });

  test('high blood pressure lowers the sodium limit', () {
    final d = person()..conditions.add('hypertension');
    expect(computePlan(d).sodiumLimitMg, 1500);
    expect(computePlan(person()).sodiumLimitMg, 2000);
  });

  test('old profiles without goals still work', () {
    final d = OnboardingData()
      ..sex = 'female'
      ..age = 22
      ..heightCm = 160
      ..weightKg = 60
      ..goalDetail = 'get_toned';
    expect(computePlan(d).mode, 'recomp');
  });
}
