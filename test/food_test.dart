import 'package:flutter_test/flutter_test.dart';
import 'package:lyfe_app/features/log/food.dart';

void main() {
  test('shared food values (per 100 g) are scaled to one serving', () {
    final egg = Food.fromSharedRow({
      'id': 'egg_boiled', 'name': 'Egg (boiled)', 'serving_name': '1 large egg',
      'serving_g': 50, 'kcal': 155, 'protein_g': 12.6, 'carbs_g': 1.1,
      'fat_g': 10.6, 'sodium_mg': 124, 'tag': 'nourishing',
    });
    expect(egg.kcal, closeTo(77.5, 0.01));
    expect(egg.proteinG, closeTo(6.3, 0.01));
  });

  test('log row multiplies by servings and keeps grams for shared foods', () {
    final rice = Food.fromSharedRow({
      'id': 'rice', 'name': 'Rice', 'serving_name': '1 plate', 'serving_g': 200,
      'kcal': 130, 'protein_g': 2.7, 'carbs_g': 28.2, 'fat_g': 0.3, 'sodium_mg': 1,
    });
    final row = rice.toLogRow(servings: 1.5, meal: 'lunch');
    expect(row['grams'], 300);
    expect(row['kcal'], closeTo(390, 0.01));
    expect(row['meal'], 'lunch');
  });

  test('my foods have no grams and an id starting with my:', () {
    final noodles = Food.fromMyRow({
      'id': 7, 'name': 'Masala noodles', 'serving_name': '1 pack',
      'kcal': 350, 'sodium_mg': 1200, 'tag': 'treat',
    });
    final row = noodles.toLogRow(servings: 1, meal: 'snack');
    expect(noodles.id, 'my:7');
    expect(row['grams'], isNull);
    expect(row['sodium_mg'], 1200);
  });

  test('meal is picked from the time of day', () {
    expect(mealForTime(DateTime(2026, 1, 1, 8)), 'breakfast');
    expect(mealForTime(DateTime(2026, 1, 1, 13)), 'lunch');
    expect(mealForTime(DateTime(2026, 1, 1, 17)), 'snack');
    expect(mealForTime(DateTime(2026, 1, 1, 21)), 'dinner');
  });

  test('my food with grams per serving logs grams too', () {
    final bar = Food.fromMyRow({
      'id': 3, 'name': 'Protein bar', 'serving_name': '1 bar', 'serving_g': 60,
      'kcal': 220, 'protein_g': 20,
    });
    final row = bar.toLogRow(servings: 1.5, meal: 'snack');
    expect(row['grams'], 90);
    expect(row['protein_g'], 30);
  });
}
