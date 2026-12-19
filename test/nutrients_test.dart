import 'package:flutter_test/flutter_test.dart';
import 'package:lyfe_app/features/log/food.dart';
import 'package:lyfe_app/features/nutrients/nutrients.dart';
import 'package:lyfe_app/features/onboarding/nutrition_plan.dart';

void main() {
  const plan = NutritionPlan(
    calories: 2000,
    proteinG: 80,
    carbsG: 250,
    fatG: 65,
    fiberG: 28,
    sodiumLimitMg: 2000,
    sugarLimitG: 50,
    satFatLimitG: 22,
  );

  test('women 19-30 need more iron than men', () {
    final f = dailyTargets(sex: 'female', age: 22, plan: plan);
    final m = dailyTargets(sex: 'male', age: 22, plan: plan);
    expect(f['iron_mg'], 18);
    expect(m['iron_mg'], 8);
    expect(f['sugar_g'], 50);
    expect(f['caffeine_mg'], 400);
  });

  test('natural sugar from nourishing foods does not count toward the limit', () {
    final totals = sumLogs([
      {'tag': 'nourishing', 'sugar_g': 20, 'iron_mg': 1.0},
      {'tag': 'treat', 'sugar_g': 30, 'iron_mg': 0.5},
    ]);
    expect(totals['sugar_g'], 30);
    expect(totals['iron_mg'], 1.5);
  });

  test('shared food nutrients scale per serving and into the log', () {
    final dates = Food.fromSharedRow({
      'id': 'dates', 'name': 'Dates', 'serving_name': '3 dates', 'serving_g': 24,
      'kcal': 280, 'protein_g': 2.5, 'carbs_g': 75, 'fat_g': 0.4, 'sodium_mg': 2,
      'potassium_mg': 696, 'iron_mg': 0.9,
    });
    expect(dates.micros['potassium_mg'], closeTo(167.04, 0.01));
    final row = dates.toLogRow(servings: 2, meal: 'snack');
    expect(row['potassium_mg'], closeTo(334.08, 0.01));
    expect(row.containsKey('vit_c_mg'), isFalse); // unknown stays unknown
  });

  test('limit status', () {
    final sugar = nutrientByKey('sugar_g');
    expect(statusFor(sugar, 60, 50).status, 'over');
    expect(statusFor(nutrientByKey('iron_mg'), 2, 18).status, 'low so far');
  });
}
