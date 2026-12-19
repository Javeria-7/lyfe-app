import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lyfe_app/features/onboarding/nutrition_plan.dart';
import 'package:lyfe_app/features/today/today_repository.dart';
import 'package:lyfe_app/features/today/today_widgets.dart';

void main() {
  test('first name comes from the email', () {
    expect(TodayRepository.firstNameFromEmail('javeria.rjp@gmail.com'), 'Javeria');
    expect(TodayRepository.firstNameFromEmail('ahmed_92@x.com'), 'Ahmed');
    expect(TodayRepository.firstNameFromEmail(null), 'There');
  });

  test('water target differs for men and women', () {
    expect(waterTargetMl('male'), 3000);
    expect(waterTargetMl('female'), 2200);
  });

  testWidgets('water card shows glasses and calls onAdd', (tester) async {
    var added = 0;
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        body: WaterCard(ml: 1250, targetMl: 2500, onAdd: () => added++),
      ),
    ));
    expect(find.text('1250 / 2500 ml · 5 of 10 glasses'), findsOneWidget);
    await tester.tap(find.byTooltip('Add a glass of water'));
    expect(added, 1);
  });
}
