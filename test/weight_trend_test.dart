import 'package:flutter_test/flutter_test.dart';
import 'package:lyfe_app/features/rhythm/weight_trend.dart';

List<WeightPoint> days(List<double> kgs) => [
      for (var i = 0; i < kgs.length; i++) WeightPoint(DateTime(2026, 12, 1 + i), kgs[i]),
    ];

void main() {
  test('trend moves only 10% towards a sudden jump', () {
    final t = trendLine(days([78, 78, 79]));
    expect(t.last, closeTo(78.1, 0.001));
  });

  test('a big overnight jump after salty food is flagged as water', () {
    final alert = detectWaterWeight(
      latestKg: 79.3, previousKg: 78.2,
      sodiumYesterdayMg: 2600, sodiumLimitMg: 2000,
      workoutYesterday: 'legs',
    );
    expect(alert, isNotNull);
    expect(alert!.jumpKg, closeTo(1.1, 0.001));
    expect(alert.reasons, contains('salty food yesterday'));
    expect(alert.reasons, contains('muscle soreness after training'));
  });

  test('small daily changes are not flagged', () {
    expect(detectWaterWeight(latestKg: 78.4, previousKg: 78.0), isNull);
    expect(detectWaterWeight(latestKg: 78.4, previousKg: null), isNull);
  });

  test('two-week change needs enough data', () {
    expect(recentChange(days([78, 77.9])), isNull);
    expect(recentChange(days([79, 78.8, 78.6, 78.5, 78.3])), lessThan(0));
  });
}
