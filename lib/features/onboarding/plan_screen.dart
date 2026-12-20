import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../app/theme.dart';
import '../../widgets/gradient_button.dart';
import 'nutrition_plan.dart';
import 'onboarding_data.dart';
import 'onboarding_widgets.dart';

/// "Your plan is ready": shows the targets and saves the profile.
class PlanScreen extends StatefulWidget {
  const PlanScreen({super.key});

  @override
  State<PlanScreen> createState() => _PlanScreenState();
}

class _PlanScreenState extends State<PlanScreen> {
  bool _saving = false;

  Future<void> _save() async {
    final client = Supabase.instance.client;
    final userId = client.auth.currentUser?.id;
    if (userId == null) return;
    setState(() => _saving = true);
    try {
      await client.from('profiles').upsert(onboarding.toProfileRow(userId));
      onboarding.editing = false;
      if (mounted) context.go('/today');
    } catch (e) {
      if (mounted) {
        showLyfeError(context, 'Could not save your plan. Check your internet and try again.');
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Widget _macro(String value, String label, Color bg, Color fg) => Expanded(
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 14),
          decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(18)),
          child: Column(
            children: [
              Text(value, style: lyfeDisplay(22, color: fg)),
              const SizedBox(height: 2),
              Text(label, style: const TextStyle(fontSize: 12, color: LyfeColors.soft)),
            ],
          ),
        ),
      );

  Widget _limitRow(String label, String value) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 4),
        child: Row(
          children: [
            Expanded(child: Text(label, style: const TextStyle(color: LyfeColors.soft))),
            Text(value, style: const TextStyle(fontWeight: FontWeight.w700)),
          ],
        ),
      );

  @override
  Widget build(BuildContext context) {
    // Came here without the basics (e.g. page refresh)? Go back and fill them.
    if (onboarding.age == null || onboarding.weightKg == null || onboarding.heightCm == null) {
      WidgetsBinding.instance.addPostFrameCallback((_) => context.go('/onboarding/basics'));
      return const Scaffold();
    }
    final plan = computePlan(onboarding);
    final goalText = 'calories a day · ${goalModes[plan.mode]!.label}\n'
        '${macroStyles[plan.style]!.label} · ${plan.carbsPct}% carbs · ${plan.proteinPct}% protein · ${plan.fatPct}% fat';

    return Scaffold(
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(22, 40, 22, 24),
          children: [
            const Text('your plan is ready',
                textAlign: TextAlign.center,
                style: TextStyle(color: LyfeColors.lime, fontWeight: FontWeight.w700)),
            const SizedBox(height: 12),
            // Number counts up for a satisfying reveal
            TweenAnimationBuilder<double>(
              tween: Tween(begin: 0, end: plan.calories.toDouble()),
              duration: const Duration(milliseconds: 900),
              curve: Curves.easeOutCubic,
              builder: (context, v, _) => Text(v.round().toString(),
                  textAlign: TextAlign.center, style: lyfeDisplay(64)),
            ),
            Text(goalText,
                textAlign: TextAlign.center,
                style: const TextStyle(fontSize: 15, color: LyfeColors.soft)),
            const SizedBox(height: 26),
            Row(
              children: [
                _macro('${plan.proteinG} g', 'protein', const Color(0xFF1F1B33), LyfeColors.lavender),
                const SizedBox(width: 10),
                _macro('${plan.carbsG} g', 'carbs', const Color(0xFF2A2119), const Color(0xFFFFC7A8)),
                const SizedBox(width: 10),
                _macro('${plan.fatG} g', 'fat', const Color(0xFF172621), const Color(0xFF9DF0D2)),
              ],
            ),
            const SizedBox(height: 14),
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                  color: LyfeColors.field, borderRadius: BorderRadius.circular(22)),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text("daily limits we'll watch",
                      style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700)),
                  const SizedBox(height: 8),
                  _limitRow('sodium', 'under ${plan.sodiumLimitMg} mg'),
                  _limitRow('added sugar', 'under ${plan.sugarLimitG} g'),
                  _limitRow('saturated fat', 'under ${plan.satFatLimitG} g'),
                  _limitRow('fibre', 'aim for ${plan.fiberG} g'),
                ],
              ),
            ),
            const SizedBox(height: 14),
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                  color: LyfeColors.field, borderRadius: BorderRadius.circular(22)),
              child: const Text(
                'Plus 19 vitamins & minerals, each with a target and a safe upper limit, '
                'so supplements never overshoot.',
                style: TextStyle(fontSize: 13, height: 1.5, color: LyfeColors.soft),
              ),
            ),
            const SizedBox(height: 28),
            GradientButton(label: 'Start my day', loading: _saving, onPressed: _save),
            const SizedBox(height: 10),
            const Text('Based on WHO, NIH and sports-nutrition research. Change it anytime in Today → ··· → My goals & macros.',
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 12, color: LyfeColors.muted)),
          ],
        ),
      ),
    );
  }
}
