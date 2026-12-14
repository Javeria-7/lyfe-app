import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../app/theme.dart';
import 'onboarding_data.dart';
import 'onboarding_widgets.dart';

/// Step 3 of 5 · Your day-to-day
class YourDayScreen extends StatefulWidget {
  const YourDayScreen({super.key});

  @override
  State<YourDayScreen> createState() => _YourDayScreenState();
}

class _YourDayScreenState extends State<YourDayScreen> {
  Future<void> _pickTime(bool wake) async {
    final picked = await showTimePicker(
      context: context,
      initialTime: wake ? onboarding.wake : onboarding.sleep,
    );
    if (picked == null) return;
    setState(() {
      if (wake) {
        onboarding.wake = picked;
      } else {
        onboarding.sleep = picked;
      }
    });
  }

  Widget _timeCard(String label, TimeOfDay time, bool wake) => Expanded(
        child: Material(
          color: LyfeColors.field,
          borderRadius: BorderRadius.circular(16),
          child: InkWell(
            borderRadius: BorderRadius.circular(16),
            onTap: () => _pickTime(wake),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(label,
                      style: const TextStyle(
                          fontSize: 12, fontWeight: FontWeight.w700, color: LyfeColors.muted)),
                  const SizedBox(height: 2),
                  Text(time.format(context), style: lyfeDisplay(22, weight: FontWeight.w600)),
                ],
              ),
            ),
          ),
        ),
      );

  @override
  Widget build(BuildContext context) {
    return OnboardingScaffold(
      step: 3,
      title: 'your day-to-day',
      subtitle: 'So your coach suggests food that fits your routine, place and pocket.',
      buttonLabel: 'Continue',
      onBack: () => context.go('/onboarding/basics'),
      onNext: () => context.go('/onboarding/health'),
      children: [
        const SectionLabel('I am a…'),
        PillChoices(
          options: const [
            ('student', 'student'),
            ('doctor_nurse', 'doctor / nurse'),
            ('office', '9–5 job'),
            ('night_shift', 'night shifts'),
            ('home', 'at home'),
            ('athlete', 'athlete'),
          ],
          isSelected: (v) => onboarding.role == v,
          onTap: (v) => setState(() => onboarding.role = v),
        ),
        const SizedBox(height: 18),
        const SectionLabel('I mostly eat at…'),
        PillChoices(
          options: const [
            ('home', 'home'),
            ('hostel', 'hostel / mess'),
            ('canteen', 'office canteen'),
            ('takeaway', 'takeaway'),
          ],
          isSelected: (v) => onboarding.eatPlace == v,
          onTap: (v) => setState(() => onboarding.eatPlace = v),
        ),
        const SizedBox(height: 18),
        const SectionLabel('daily food budget'),
        PillChoices(
          options: const [
            ('under_500', '< Rs 500'),
            ('500_1000', 'Rs 500–1k'),
            ('over_1000', 'Rs 1k+'),
            ('skip', 'skip'),
          ],
          isSelected: (v) => onboarding.budget == v,
          onTap: (v) => setState(() => onboarding.budget = v),
          selectedColor: LyfeColors.peach,
        ),
        const SizedBox(height: 18),
        Row(
          children: [
            _timeCard('I wake up', onboarding.wake, true),
            const SizedBox(width: 10),
            _timeCard('I sleep', onboarding.sleep, false),
          ],
        ),
      ],
    );
  }
}
