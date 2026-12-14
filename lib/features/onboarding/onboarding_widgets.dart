import 'package:flutter/material.dart';

import '../../app/theme.dart';
import '../../widgets/gradient_button.dart';
import '../../widgets/step_progress.dart';

/// Layout shared by onboarding steps: back + progress, title, content, button.
class OnboardingScaffold extends StatelessWidget {
  const OnboardingScaffold({
    super.key,
    required this.step,
    required this.title,
    required this.subtitle,
    required this.children,
    required this.buttonLabel,
    required this.onNext,
    this.onBack,
    this.trailing,
  });

  final int step;
  final String title;
  final String subtitle;
  final List<Widget> children;
  final String buttonLabel;
  final VoidCallback onNext;
  final VoidCallback? onBack;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: Column(
          children: [
            Expanded(
              child: ListView(
                padding: const EdgeInsets.fromLTRB(22, 12, 22, 16),
                children: [
                  Row(
                    children: [
                      if (onBack != null) ...[
                        LyfeBackButton(onPressed: onBack!),
                        const SizedBox(width: 12),
                      ],
                      Expanded(child: StepProgress(step: step)),
                      if (trailing != null) trailing!,
                    ],
                  ),
                  const SizedBox(height: 26),
                  Text(title, style: lyfeDisplay(30)),
                  const SizedBox(height: 6),
                  Text(subtitle,
                      style: const TextStyle(fontSize: 14, height: 1.5, color: LyfeColors.soft)),
                  const SizedBox(height: 20),
                  ...children,
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(22, 0, 22, 20),
              child: GradientButton(label: buttonLabel, onPressed: onNext),
            ),
          ],
        ),
      ),
    );
  }
}

/// Small grey heading above a group of choices.
class SectionLabel extends StatelessWidget {
  const SectionLabel(this.text, {super.key});

  final String text;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(bottom: 8),
        child: Text(text,
            style: const TextStyle(
                fontSize: 13, fontWeight: FontWeight.w700, color: LyfeColors.muted)),
      );
}

/// Rounded pill choices (single or multi select is decided by the caller).
class PillChoices extends StatelessWidget {
  const PillChoices({
    super.key,
    required this.options,
    required this.isSelected,
    required this.onTap,
    this.selectedColor = LyfeColors.violet,
  });

  final List<(String value, String label)> options;
  final bool Function(String value) isSelected;
  final void Function(String value) onTap;
  final Color selectedColor;

  @override
  Widget build(BuildContext context) {
    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: [
        for (final (value, label) in options)
          Semantics(
            button: true,
            selected: isSelected(value),
            child: Material(
              color: isSelected(value) ? selectedColor : LyfeColors.field,
              shape: const StadiumBorder(),
              child: InkWell(
                customBorder: const StadiumBorder(),
                onTap: () => onTap(value),
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                  child: Text(
                    label,
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: isSelected(value) ? FontWeight.w700 : FontWeight.w600,
                      color: isSelected(value) ? LyfeColors.bgDeep : const Color(0xFFE8DFF5),
                    ),
                  ),
                ),
              ),
            ),
          ),
      ],
    );
  }
}

/// A row with a title, small description and an on/off switch.
class SwitchCard extends StatelessWidget {
  const SwitchCard({
    super.key,
    required this.title,
    required this.subtitle,
    required this.value,
    required this.onChanged,
  });

  final String title;
  final String subtitle;
  final bool value;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(16, 10, 10, 10),
      decoration: BoxDecoration(
          color: LyfeColors.field, borderRadius: BorderRadius.circular(18)),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w700)),
                const SizedBox(height: 2),
                Text(subtitle, style: const TextStyle(fontSize: 12, color: LyfeColors.muted)),
              ],
            ),
          ),
          Switch(value: value, onChanged: onChanged, activeTrackColor: LyfeColors.violet),
        ],
      ),
    );
  }
}

void showLyfeError(BuildContext context, String message) {
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text(message)));
}
