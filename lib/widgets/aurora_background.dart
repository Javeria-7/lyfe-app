import 'package:flutter/material.dart';

import '../app/theme.dart';

/// Soft violet / pink / cyan glows that drift slowly behind a screen.
class AuroraBackground extends StatefulWidget {
  const AuroraBackground({super.key});

  @override
  State<AuroraBackground> createState() => _AuroraBackgroundState();
}

class _AuroraBackgroundState extends State<AuroraBackground>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller =
      AnimationController(vsync: this, duration: const Duration(seconds: 10));

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (MediaQuery.of(context).disableAnimations) {
      _controller.stop();
    } else if (!_controller.isAnimating) {
      _controller.repeat(reverse: true);
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Widget _orb(Color color, double size, double alpha) => Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          gradient: RadialGradient(colors: [
            color.withValues(alpha: alpha),
            color.withValues(alpha: 0),
          ]),
        ),
      );

  @override
  Widget build(BuildContext context) {
    return IgnorePointer(
      child: AnimatedBuilder(
        animation: _controller,
        builder: (context, _) {
          final d = Curves.easeInOut.transform(_controller.value) * 28;
          return Stack(
            children: [
              Positioned(top: -30 + d, left: -120 + d,
                  child: _orb(const Color(0xFF8B5CFF), 380, 0.55)),
              Positioned(top: 60 - d, right: -150 + d,
                  child: _orb(const Color(0xFFFF5CAA), 340, 0.38)),
              Positioned(top: 300 + d, left: 40 - d,
                  child: _orb(LyfeColors.cyan, 320, 0.28)),
            ],
          );
        },
      ),
    );
  }
}
