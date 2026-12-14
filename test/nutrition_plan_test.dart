import 'package:flutter_test/flutter_test.dart';
import 'package:lyfe_app/features/onboarding/nutrition_plan.dart';
import 'package:lyfe_app/features/onboarding/onboarding_data.dart';

OnboardingData person({
  String sex = 'male',
  int age = 24,
  double height = 178,
  double weight = 78,
  String activity = 'moderate',
  String goal = 'gain',
  String detail = 'build_muscle',
}) =>
    OnboardingData()
      ..sex = sex
      ..age = age
      ..heightCm = height
      ..weightKg = weight
      ..activity = activity
      ..goal = goal
      ..goalDetail = detail;

void main() {
  test('gym guy building muscle matches the design numbers', () {
    final p = computePlan(person());
    expect(p.calories, 3031); // design shows 3,030 (rounded)
    expect(p.proteinG, 125);
    expect(p.fatG, 91);
    expect(p.carbsG, 428);
  });

  test('weight loss never goes below the safety floor', () {
    final p = computePlan(person(
        sex: 'female', age: 60, height: 145, weight: 40,
        activity: 'sedentary', goal: 'lose', detail: 'lose_fat'));
    expect(p.calories, greaterThanOrEqualTo(1200));
  });

  test('high blood pressure lowers the sodium limit', () {
    final d = person()..conditions.add('hypertension');
    expect(computePlan(d).sodiumLimitMg, 1500);
    expect(computePlan(person()).sodiumLimitMg, 2000);
  });
}
