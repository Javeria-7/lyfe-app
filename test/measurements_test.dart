import 'package:flutter_test/flutter_test.dart';
import 'package:lyfe_app/features/rhythm/measurements.dart';

void main() {
  test('inches and cm convert both ways', () {
    expect(toUnit(76.2, 'in'), closeTo(30, 0.001));
    expect(fromUnit(30, 'in'), closeTo(76.2, 0.001));
    expect(toUnit(80, 'cm'), 80);
  });

  test('waist change uses first and latest entry that has it', () {
    final h = [
      Measurement(DateTime(2026, 11, 1), {'waist_cm': 82, 'hip_cm': 100}),
      Measurement(DateTime(2026, 11, 15), {'hip_cm': 99}),
      Measurement(DateTime(2026, 12, 1), {'waist_cm': 79}),
    ];
    expect(changeCm(h, 'waist_cm'), -3);
    expect(changeCm(h, 'hip_cm'), -1);
    expect(changeCm(h, 'arm_cm'), isNull);
  });

  test('waist-to-height ratio guide', () {
    expect(waistToHeight(76, 160)!.note, contains('healthy'));
    expect(waistToHeight(90, 160)!.note, contains('a bit high'));
    expect(waistToHeight(null, 160), isNull);
  });
}
