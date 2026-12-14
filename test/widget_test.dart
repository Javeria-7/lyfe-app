// Replaces Flutter's default counter test (which would fail with our app).
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lyfe_app/widgets/gradient_button.dart';
import 'package:lyfe_app/widgets/step_progress.dart';

Widget _wrap(Widget child) => MaterialApp(home: Scaffold(body: Center(child: child)));

void main() {
  testWidgets('GradientButton shows its label and reacts to taps', (tester) async {
    var taps = 0;
    await tester.pumpWidget(_wrap(GradientButton(label: 'Get started', onPressed: () => taps++)));

    expect(find.text('Get started'), findsOneWidget);
    await tester.tap(find.text('Get started'));
    expect(taps, 1);
  });

  testWidgets('GradientButton shows a spinner and ignores taps while loading', (tester) async {
    var taps = 0;
    await tester.pumpWidget(
        _wrap(GradientButton(label: 'Save', loading: true, onPressed: () => taps++)));

    expect(find.byType(CircularProgressIndicator), findsOneWidget);
    expect(find.text('Save'), findsNothing);
    await tester.tap(find.byType(GradientButton));
    expect(taps, 0);
  });

  testWidgets('StepProgress announces the step for screen readers', (tester) async {
    await tester.pumpWidget(_wrap(const SizedBox(width: 300, child: StepProgress(step: 2))));
    expect(find.bySemanticsLabel('Step 2 of 5'), findsOneWidget);
  });
}
