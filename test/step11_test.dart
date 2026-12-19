import 'package:flutter_test/flutter_test.dart';
import 'package:lyfe_app/features/cycle/cycle_logic.dart';
import 'package:lyfe_app/features/notes/quick_notes_repository.dart';
import 'package:lyfe_app/features/nutrients/limit_check.dart';
import 'package:lyfe_app/features/today/eighty_twenty_card.dart';

void main() {
  test('period started at night and ended in the morning counts calendar days', () {
    final p = PeriodEntry(
      id: 1,
      start: DateTime(2026, 12, 1, 23, 30), // Mon night
      end: DateTime(2026, 12, 5, 8), // Fri morning
      flow: 'medium',
    );
    expect(p.days, 5);
    expect(timeOfDay(p.start), 'night');
    expect(timeOfDay(p.end!), 'morning');
    expect(p.isOngoing(DateTime(2026, 12, 6)), isFalse);
    expect(averagePeriodDays([p]), 5);
  });

  test('a period with no end is ongoing for up to 10 days', () {
    final p = PeriodEntry(id: 2, start: DateTime(2026, 12, 10, 9));
    expect(p.isOngoing(DateTime(2026, 12, 13)), isTrue);
    expect(p.isOngoing(DateTime(2026, 12, 25)), isFalse);
  });

  test('80/20 counts treats by calories over the week', () {
    final d = EightyTwenty.from([
      {'kcal': 800, 'tag': 'nourishing'},
      {'kcal': 800, 'tag': 'balanced'},
      {'kcal': 400, 'tag': 'treat'},
      {'kcal': 100}, // untagged = everyday
    ], dailyCalories: 2000);
    expect(d.everydayPct, 81);
    expect(d.treatRoomKcal, 2400); // 2000 × 7 × 20% − 400
  });

  test('limit heads-up: over beats close, fine says nothing', () {
    final targets = {'sugar_g': 50.0, 'sodium_mg': 2000.0, 'sat_fat_g': 20.0, 'caffeine_mg': 400.0};
    expect(limitMessage({'sugar_g': 10, 'sodium_mg': 500}, targets), isNull);
    expect(limitMessage({'sugar_g': 45}, targets), contains('close'));
    expect(limitMessage({'sugar_g': 45, 'sodium_mg': 2600}, targets), contains('sodium'));
    expect(limitMessage({'sodium_mg': 2600}, targets), contains('over'));
  });

  test('AI items keep sugar and caffeine for the limits', () {
    final item = ParsedItem.fromJson(
        {'name': 'Pepsi', 'amount': '1 regular', 'kcal': 150, 'sugar_g': 41, 'caffeine_mg': 38});
    final row = item.toLogRow('snack');
    expect(row['sugar_g'], 41);
    expect(row['caffeine_mg'], 38);
    expect(row.containsKey('fiber_g'), isFalse);
  });
}
