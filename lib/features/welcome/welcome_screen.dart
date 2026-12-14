import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../app/theme.dart';
import '../../widgets/aurora_background.dart';
import '../../widgets/glow_rings.dart';
import '../../widgets/gradient_button.dart';

/// Screen 1 · Welcome (matches the design canvas).
class WelcomeScreen extends StatelessWidget {
  const WelcomeScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: LyfeColors.bgDeep,
      body: Stack(
        children: [
          const Positioned.fill(child: AuroraBackground()),
          SafeArea(
            // LayoutBuilder + scroll = no overflow on small phones,
            // but the button still sits at the bottom on tall ones.
            child: LayoutBuilder(
              builder: (context, constraints) => SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(24, 12, 24, 24),
                child: ConstrainedBox(
                  constraints: BoxConstraints(minHeight: constraints.maxHeight - 36),
                  child: IntrinsicHeight(
                    child: Column(
                      children: [
                        _Header(onLogIn: () => context.go('/auth?mode=login')),
                        const SizedBox(height: 30),
                        const GlowRings(size: 210),
                        const SizedBox(height: 34),
                        const _Headline(),
                        const SizedBox(height: 26),
                        const _FeatureRow(),
                        const Spacer(),
                        const SizedBox(height: 24),
                        GradientButton(
                          label: "Get started, it's free",
                          icon: Icons.arrow_forward_rounded,
                          onPressed: () => context.go('/auth'),
                        ),
                        const SizedBox(height: 12),
                        const Text('No ads · your data is never sold',
                            style: TextStyle(fontSize: 12, color: LyfeColors.muted)),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _Header extends StatelessWidget {
  const _Header({required this.onLogIn});

  final VoidCallback onLogIn;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        const LyfeLogo(size: 30),
        const SizedBox(width: 8),
        Text('lyfe', style: lyfeDisplay(26)),
        const Spacer(),
        TextButton(
          onPressed: onLogIn,
          child: const Text('Log in',
              style: TextStyle(color: LyfeColors.lavender, fontSize: 14, fontWeight: FontWeight.w600)),
        ),
      ],
    );
  }
}

class _Headline extends StatelessWidget {
  const _Headline();

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Text('your body. your rules.', textAlign: TextAlign.center, style: lyfeDisplay(34)),
        // Gradient text for "your rhythm."
        ShaderMask(
          shaderCallback: (bounds) => const LinearGradient(
            colors: [LyfeColors.lime, LyfeColors.cyan, LyfeColors.lavender],
          ).createShader(bounds),
          child: Text('your rhythm.', style: lyfeDisplay(34, color: Colors.white)),
        ),
        const SizedBox(height: 12),
        const Text(
          'Food, sleep, mood and movement in one place, with a coach that fits your day and your budget.',
          textAlign: TextAlign.center,
          style: TextStyle(fontSize: 15, height: 1.5, color: Color(0xFFD9D0EA)),
        ),
      ],
    );
  }
}

class _FeatureRow extends StatelessWidget {
  const _FeatureRow();

  @override
  Widget build(BuildContext context) {
    const items = [
      (icon: Icons.photo_camera_outlined, label: 'snap a meal', color: LyfeColors.lime),
      (icon: Icons.mic_none_rounded, label: 'say it', color: LyfeColors.lavender),
      (icon: Icons.qr_code_scanner_rounded, label: 'scan a label', color: LyfeColors.cyan),
    ];
    return Row(
      children: [
        for (var i = 0; i < items.length; i++) ...[
          Expanded(
            child: Container(
              padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 8),
              decoration: BoxDecoration(
                color: Colors.white.withValues(alpha: 0.06),
                border: Border.all(color: Colors.white.withValues(alpha: 0.12)),
                borderRadius: BorderRadius.circular(18),
              ),
              child: Column(
                children: [
                  Icon(items[i].icon, color: items[i].color, size: 22),
                  const SizedBox(height: 8),
                  Text(items[i].label,
                      style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600)),
                ],
              ),
            ),
          ),
          if (i < items.length - 1) const SizedBox(width: 10),
        ],
      ],
    );
  }
}
