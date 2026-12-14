import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../app/theme.dart';
import 'onboarding_data.dart';
import 'onboarding_widgets.dart';

/// Step 5 of 5 · Your data, your rules
class PrivacyScreen extends StatefulWidget {
  const PrivacyScreen({super.key});

  @override
  State<PrivacyScreen> createState() => _PrivacyScreenState();
}

class _PrivacyScreenState extends State<PrivacyScreen> {
  static const _promises = [
    ('never sold, never shared for ads', 'No advertisers, no data brokers. Ever.'),
    ('health & cycle data encrypted', 'Only you can see your logs.'),
    ('delete everything in one tap', 'Gone from our servers, not just hidden.'),
    ('guidance, not diagnosis', "We'll tell you when to see a doctor."),
  ];

  @override
  Widget build(BuildContext context) {
    return OnboardingScaffold(
      step: 5,
      title: 'your data, your rules',
      subtitle: 'Our promises, in plain words.',
      buttonLabel: 'Agree & build my plan',
      onBack: () => context.go('/onboarding/health'),
      onNext: () => context.go('/onboarding/plan'),
      children: [
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
          decoration: BoxDecoration(
              color: LyfeColors.field, borderRadius: BorderRadius.circular(22)),
          child: Column(
            children: [
              for (var i = 0; i < _promises.length; i++)
                Container(
                  padding: const EdgeInsets.symmetric(vertical: 13),
                  decoration: BoxDecoration(
                    border: i < _promises.length - 1
                        ? const Border(bottom: BorderSide(color: Color(0xFF241E30)))
                        : null,
                  ),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Icon(Icons.check_rounded, color: LyfeColors.lime, size: 20),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(_promises[i].$1,
                                style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w700)),
                            const SizedBox(height: 2),
                            Text(_promises[i].$2,
                                style: const TextStyle(fontSize: 12, color: LyfeColors.muted)),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
            ],
          ),
        ),
        const SizedBox(height: 14),
        SwitchCard(
          title: "help improve Lyfe's AI",
          subtitle: 'anonymous, and off unless you turn it on',
          value: onboarding.aiOptIn,
          onChanged: (v) => setState(() => onboarding.aiOptIn = v),
        ),
      ],
    );
  }
}
