import 'package:flutter_test/flutter_test.dart';
import 'package:lyfe_app/features/notes/quick_notes_repository.dart';

void main() {
  test('AI item becomes a food log row with its amount in the name', () {
    final item = ParsedItem.fromJson({
      'name': 'Roti', 'amount': '2 medium', 'grams': 80, 'kcal': 240,
      'protein_g': 8, 'carbs_g': 46, 'fat_g': 2, 'sodium_mg': 300, 'tag': 'nourishing',
    });
    final row = item.toLogRow('lunch');
    expect(row['name'], 'Roti (2 medium)');
    expect(row['kcal'], 240);
    expect(row['meal'], 'lunch');
    expect(row['food_id'], 'ai_note');
  });

  test('items start selected and missing numbers stay empty', () {
    final item = ParsedItem.fromJson({'name': 'Chai', 'amount': '1 cup', 'kcal': 90});
    expect(item.selected, isTrue);
    expect(item.toLogRow('snack')['protein_g'], isNull);
  });
}
