import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../app/theme.dart';
import 'onboarding_data.dart';
import 'onboarding_widgets.dart';

/// Step 2 of 5 · The basics
class BasicsScreen extends StatefulWidget {
  const BasicsScreen({super.key});

  @override
  State<BasicsScreen> createState() => _BasicsScreenState();
}

class _BasicsScreenState extends State<BasicsScreen> {
  late final _age = TextEditingController(text: onboarding.age?.toString() ?? '');
  late final _height =
      TextEditingController(text: onboarding.heightCm?.toStringAsFixed(0) ?? '');
  late final _weight =
      TextEditingController(text: onboarding.weightKg?.toStringAsFixed(0) ?? '');

  // what the user sees → (engine goal, detail)
  static const _goals = {
    'lose_fat': 'lose',
    'build_muscle': 'gain',
    'get_toned': 'maintain',
    'eat_better': 'maintain',
    'more_energy': 'maintain',
    'stay': 'maintain',
  };

  @override
  void dispose() {
    _age.dispose();
    _height.dispose();
    _weight.dispose();
    super.dispose();
  }

  void _next() {
    final age = int.tryParse(_age.text.trim());
    final height = double.tryParse(_height.text.trim());
    final weight = double.tryParse(_weight.text.trim());

    if (age == null || age < 18 || age > 100) {
      return showLyfeError(context, 'Lyfe is for ages 18+. Please enter your age.');
    }
    if (height == null || height < 120 || height > 230) {
      return showLyfeError(context, 'Enter your height in cm (for example 165).');
    }
    if (weight == null || weight < 30 || weight > 300) {
      return showLyfeError(context, 'Enter your weight in kg (for example 60).');
    }
    onboarding
      ..age = age
      ..heightCm = height
      ..weightKg = weight;
    context.go('/onboarding/day');
  }

  Widget _numberField(String label, TextEditingController c) => Expanded(
        child: TextField(
          controller: c,
          keyboardType: TextInputType.number,
          inputFormatters: [FilteringTextInputFormatter.allow(RegExp(r'[0-9.]'))],
          style: lyfeDisplay(22, weight: FontWeight.w600),
          decoration: InputDecoration(labelText: label),
        ),
      );

  @override
  Widget build(BuildContext context) {
    return OnboardingScaffold(
      step: 2,
      title: 'the basics',
      subtitle: 'We use these to work out your calories, protein and vitamins.',
      buttonLabel: 'Continue',
      onNext: _next,
      onBack: () => onboarding.editing
          ? context.go('/settings')
          : Supabase.instance.client.auth.signOut(),
      children: [
        const SectionLabel('body (for the nutrition maths)'),
        PillChoices(
          options: const [('female', 'female'), ('male', 'male')],
          isSelected: (v) => onboarding.sex == v,
          onTap: (v) => setState(() => onboarding.sex = v),
          selectedColor: LyfeColors.lavender,
        ),
        const SizedBox(height: 18),
        Row(
          children: [
            _numberField('age', _age),
            const SizedBox(width: 10),
            _numberField('height cm', _height),
            const SizedBox(width: 10),
            _numberField('weight kg', _weight),
          ],
        ),
        const SizedBox(height: 18),
        const SectionLabel('how active are you?'),
        PillChoices(
          options: const [
            ('sedentary', 'mostly sitting'),
            ('light', 'light'),
            ('moderate', 'gym 3–5×/week'),
            ('very_active', 'very active'),
          ],
          isSelected: (v) => onboarding.activity == v,
          onTap: (v) => setState(() => onboarding.activity = v),
          selectedColor: LyfeColors.cyan,
        ),
        const SizedBox(height: 18),
        const SectionLabel('your main goal'),
        PillChoices(
          options: const [
            ('lose_fat', 'lose fat'),
            ('build_muscle', 'build muscle'),
            ('get_toned', 'get toned'),
            ('eat_better', 'eat better'),
            ('more_energy', 'more energy'),
            ('stay', 'stay as I am'),
          ],
          isSelected: (v) => onboarding.goalDetail == v,
          onTap: (v) => setState(() {
            onboarding.goalDetail = v;
            onboarding.goal = _goals[v]!;
          }),
          selectedColor: LyfeColors.lime,
        ),
      ],
    );
  }
}
