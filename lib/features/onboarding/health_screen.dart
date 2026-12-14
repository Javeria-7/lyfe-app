import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../app/theme.dart';
import 'onboarding_data.dart';
import 'onboarding_widgets.dart';

/// Step 4 of 5 · Health (optional, skippable)
class HealthScreen extends StatefulWidget {
  const HealthScreen({super.key});

  @override
  State<HealthScreen> createState() => _HealthScreenState();
}

class _HealthScreenState extends State<HealthScreen> {
  void _toggleCondition(String v) => setState(() {
        if (v == 'none') {
          onboarding.conditions.clear();
        } else if (!onboarding.conditions.remove(v)) {
          onboarding.conditions.add(v);
        }
      });

  void _toggleAvoid(String v) => setState(() {
        if (!onboarding.avoidFoods.remove(v)) onboarding.avoidFoods.add(v);
      });

  Future<void> _addSupplement() async {
    final controller = TextEditingController();
    final name = await showDialog<String>(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: LyfeColors.surface,
        title: const Text('Add a supplement'),
        content: TextField(
          controller: controller,
          autofocus: true,
          decoration: const InputDecoration(hintText: 'e.g. vitamin D, iron, whey'),
          onSubmitted: (v) => Navigator.pop(context, v),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancel')),
          TextButton(
              onPressed: () => Navigator.pop(context, controller.text),
              child: const Text('Add')),
        ],
      ),
    );
    controller.dispose();
    final clean = name?.trim() ?? '';
    if (clean.isNotEmpty) setState(() => onboarding.supplements.add(clean));
  }

  @override
  Widget build(BuildContext context) {
    return OnboardingScaffold(
      step: 4,
      title: 'anything we should know?',
      subtitle: 'Optional. It keeps your targets and alerts safe for you. Encrypted, never shared.',
      buttonLabel: 'Continue',
      onBack: () => context.go('/onboarding/day'),
      onNext: () => context.go('/onboarding/privacy'),
      trailing: TextButton(
        onPressed: () => context.go('/onboarding/privacy'),
        child: const Text('Skip', style: TextStyle(color: LyfeColors.lavender)),
      ),
      children: [
        const SectionLabel('health conditions'),
        PillChoices(
          options: const [
            ('none', 'none'),
            ('hypertension', 'high BP'),
            ('type2_diabetes', 'diabetes'),
            ('prediabetes', 'prediabetes'),
            ('pcos', 'PCOS'),
            ('hypothyroidism', 'thyroid'),
            ('anemia', 'anaemia'),
            ('high_cholesterol', 'high cholesterol'),
            ('kidney_disease', 'kidney'),
          ],
          isSelected: (v) =>
              v == 'none' ? onboarding.conditions.isEmpty : onboarding.conditions.contains(v),
          onTap: _toggleCondition,
        ),
        const SizedBox(height: 18),
        const SectionLabel('supplements you take'),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final s in onboarding.supplements)
              InputChip(
                label: Text(s),
                onDeleted: () => setState(() => onboarding.supplements.remove(s)),
                backgroundColor: const Color(0xFF13282B),
                side: BorderSide.none,
                shape: const StadiumBorder(),
              ),
            ActionChip(
              label: const Text('+ add'),
              onPressed: _addSupplement,
              backgroundColor: LyfeColors.field,
              side: const BorderSide(color: LyfeColors.border),
              shape: const StadiumBorder(),
            ),
          ],
        ),
        const SizedBox(height: 18),
        const SectionLabel('foods you avoid'),
        PillChoices(
          options: const [
            ('lactose', 'lactose'),
            ('nuts', 'nuts'),
            ('gluten', 'gluten'),
            ('vegetarian', 'vegetarian'),
          ],
          isSelected: onboarding.avoidFoods.contains,
          onTap: _toggleAvoid,
          selectedColor: LyfeColors.mint,
        ),
        if (onboarding.sex == 'female') ...[
          const SizedBox(height: 18),
          SwitchCard(
            title: 'cycle syncing',
            subtitle: 'period, phases and symptoms. Turn on anytime.',
            value: onboarding.cycleSync,
            onChanged: (v) => setState(() => onboarding.cycleSync = v),
          ),
        ],
      ],
    );
  }
}
