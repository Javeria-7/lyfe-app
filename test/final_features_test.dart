import 'package:flutter_test/flutter_test.dart';
import 'package:lyfe_app/features/cycle/cycle_logic.dart';
import 'package:lyfe_app/features/insights/weekly_insights.dart';
import 'package:lyfe_app/features/ramadan/ramadan_card.dart';

void main() {
  group('cycle', () {
    test('day, phase and next date from the last start', () {
      final s = computeCycle([DateTime(2026, 12, 1)], today: DateTime(2026, 12, 22))!;
      expect(s.day, 22);
      expect(s.length, 28);
      expect(s.phase, CyclePhase.luteal);
      expect(s.daysUntilNext, 7);
      expect(s.isLate, isFalse);
    });

    test('uses the user\'s own average cycle length', () {
      final starts = [DateTime(2026, 9, 1), DateTime(2026, 10, 1), DateTime(2026, 10, 31)];
      expect(averageLength(starts), 30);
    });

    test('late and very late periods are flagged', () {
      final late = computeCycle([DateTime(2026, 10, 1)], today: DateTime(2026, 11, 10))!;
      expect(late.isLate, isTrue);
      final veryLate = computeCycle([DateTime(2026, 6, 1)], today: DateTime(2026, 12, 1))!;
      expect(veryLate.seeDoctor, isTrue);
    });

    test('first days are the period phase', () {
      final s = computeCycle([DateTime(2026, 12, 1)], today: DateTime(2026, 12, 3))!;
      expect(s.phase, CyclePhase.period);
    });
  });

  group('weekly insights', () {
    test('80/20 score, salty days and averages', () {
      final s = summarise(
        foods: [
          {'eaten_at': '2026-12-10T08:00:00Z', 'kcal': 800, 'sodium_mg': 1000, 'tag': 'nourishing'},
          {'eaten_at': '2026-12-10T13:00:00Z', 'kcal': 200, 'sodium_mg': 1500, 'tag': 'treat'},
          {'eaten_at': '2026-12-11T08:00:00Z', 'kcal': 1000, 'sodium_mg': 500, 'tag': null},
        ],
        water: [{'ml': 250}, {'ml': 250}],
        workoutKinds: ['legs', 'rest', 'push'],
        weightsOldestFirst: [78.0, 77.6],
        sodiumLimitMg: 2000,
      );
      expect(s.daysLogged, 2);
      expect(s.avgKcal, 1000);
      expect(s.sodiumOverDays, 1);
      expect(s.score8020, 80);
      expect(s.workouts, 2);
      expect(s.weightChange, closeTo(-0.4, 0.001));
    });
  });

  test('iftar party skips the light snack', () {
    final plan = ramadanPlan('party');
    expect(plan.any((step) => step.$2.contains('skipped')), isTrue);
    expect(ramadanPlan('home').first.$1, 'at the azaan');
  });
}
