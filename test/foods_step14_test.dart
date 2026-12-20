import 'package:flutter_test/flutter_test.dart';
import 'package:lyfe_app/features/log/food.dart';

void main() {
  test('biscuit label: 4 pieces a serving, 24 in the pack = 6 servings', () {
    final p = packInfo(servingG: 24, piecesPerServing: 4, piecesPerPack: 24);
    expect(p.piecesPerServing, 4);
    expect(p.servingsPerPack, 6);
  });

  test('pack weight works when piece count is missing', () {
    final p = packInfo(servingG: 30, packWeightG: 75);
    expect(p.servingsPerPack, 2.5);
    expect(p.piecesPerServing, isNull);
  });

  test('a printed "servings per pack" wins', () {
    expect(packInfo(servingsPerPack: 3, servingG: 20, packWeightG: 100).servingsPerPack, 3);
  });

  test('my daily rusk keeps pieces and pack', () {
    final f = Food.fromMyRow({
      'id': 7, 'name': 'Rusk', 'serving_name': '2 rusks', 'serving_g': 30, 'kcal': 123,
      'pieces_per_serving': 2, 'servings_per_pack': 8, 'is_daily': true,
    });
    expect(f.id, 'my:7');
    expect(f.piecesPerServing, 2);
    expect(f.servingsPerPack, 8);
    expect(f.isDaily, isTrue);
    // 3 rusks = 1.5 servings
    expect(f.toLogRow(servings: 3 / 2, meal: 'snack')['kcal'], closeTo(184.5, 0.01));
  });

  test('USDA food is per 100 g and keeps its badge', () {
    final egg = Food.fromOnline({
      'id': 'usda:173424', 'source': 'usda', 'name': 'Egg, whole, cooked, hard-boiled',
      'serving_name': '1 large', 'serving_g': 50, 'kcal': 155, 'protein_g': 12.6,
      'carbs_g': 1.1, 'fat_g': 10.6, 'sodium_mg': 124, 'iron_mg': 1.2,
    });
    expect(egg.kcal, closeTo(77.5, 0.01));
    expect(egg.sourceBadge, 'USDA');
    expect(egg.micros['iron_mg'], closeTo(0.6, 0.001));
    expect(egg.toLogRow(servings: 2, meal: 'breakfast')['food_id'], 'usda:173424');
  });
}
