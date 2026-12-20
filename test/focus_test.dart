import 'package:flutter_test/flutter_test.dart';
import 'package:lyfe_app/features/focus/focus.dart';

FocusInputs inputs({
  Map<String, double> totals = const {},
  double protein = 0,
  int water = 0,
  double? sleep,
  int? bloating,
  int strength = 0,
}) =>
    FocusInputs(
      totals: totals,
      targets: const {
        'iron_mg': 18, 'vit_c_mg': 75, 'vit_a_mcg': 700, 'zinc_mg': 8, 'b12_mcg': 2.4,
        'folate_mcg': 400, 'vit_d_mcg': 15, 'sugar_g': 45, 'sodium_mg': 2000,
        'caffeine_mg': 400, 'fiber_g': 25,
      },
      proteinG: protein,
      proteinTarget: 100,
      kcal: 1800,
      kcalTarget: 1800,
      waterMl: water,
      waterTarget: 2200,
      stepsGoal: 7000,
      sleepHours: sleep,
      bloating: bloating,
      strengthThisWeek: strength,
    );

void main() {
  test('skin + hair share checks without repeating them', () {
    final c = todayChecks({'skin', 'hair'}, inputs());
    final keys = c.map((x) => x.key).toList();
    expect(keys.where((k) => k == 'protein').length, 1);
    expect(keys, containsAll(['vit_c', 'zinc', 'iron', 'b12', 'water']));
  });

  test('checks tick from real numbers', () {
    final c = todayChecks(
      {'colour'},
      inputs(totals: {'iron_mg': 15, 'vit_c_mg': 80}, water: 2300, sleep: 7.5),
    );
    bool done(String k) => c.firstWhere((x) => x.key == k).done;
    expect(done('iron'), isTrue); // 15 ≥ 80% of 18
    expect(done('vit_c'), isTrue);
    expect(done('water'), isTrue);
    expect(done('sleep'), isTrue);
    expect(done('b12'), isFalse);
  });

  test('muscle needs strength sessions and protein', () {
    final c = todayChecks({'muscle'}, inputs(protein: 95, strength: 3));
    expect(c.firstWhere((x) => x.key == 'protein').done, isTrue);
    expect(c.firstWhere((x) => x.key == 'strength').done, isTrue);
  });

  test('bloating suspects need 3 bloated days and a real difference', () {
    DateTime d(int i) => DateTime(2026, 12, i);
    final bloating = {d(1): 3, d(2): 2, d(3): 2, d(4): 0, d(5): 0, d(6): 1};
    final foods = {
      d(1): {'cola', 'roti'},
      d(2): {'cola', 'roti', 'chanay'},
      d(3): {'cola', 'roti'},
      d(4): {'roti'},
      d(5): {'roti', 'chanay'},
      d(6): {'roti'},
    };
    final s = bloatingSuspects(bloatingByDay: bloating, foodsByDay: foods);
    expect(s.map((x) => x.food), ['cola']); // roti is every day, so not a suspect
    expect(bloatingSuspects(bloatingByDay: {d(1): 3, d(2): 0}, foodsByDay: foods), isEmpty);
  });
}
