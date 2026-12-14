import 'package:flutter/material.dart';

import '../app/theme.dart';

/// The 5-segment progress bar at the top of onboarding screens.
class StepProgress extends StatelessWidget {
  const StepProgress({super.key, required this.step, this.total = 5});

  final int step; // 1-based
  final int total;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: 'Step $step of $total',
      child: Row(
        children: [
          for (var i = 1; i <= total; i++) ...[
            Expanded(
              child: Container(
                height: 5,
                decoration: BoxDecoration(
                  color: i <= step ? LyfeColors.lime : LyfeColors.surfaceHigh,
                  borderRadius: BorderRadius.circular(3),
                ),
              ),
            ),
            if (i < total) const SizedBox(width: 6),
          ],
        ],
      ),
    );
  }
}

/// Square back button used in headers.
class LyfeBackButton extends StatelessWidget {
  const LyfeBackButton({super.key, required this.onPressed});

  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: LyfeColors.surface,
      borderRadius: BorderRadius.circular(16),
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: onPressed,
        child: const SizedBox(
          width: 44,
          height: 44,
          child: Icon(Icons.chevron_left_rounded, color: LyfeColors.text, semanticLabel: 'Back'),
        ),
      ),
    );
  }
}
