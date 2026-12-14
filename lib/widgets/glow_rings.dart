import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../app/theme.dart';

/// The animated logo: three glowing rings (food, movement, rest)
/// turning at different speeds, with a pulsing core.
/// If the user turned on "reduce motion" on their phone, it stays still.
class GlowRings extends StatefulWidget {
  const GlowRings({super.key, this.size = 210, this.animate = true});

  final double size;
  final bool animate;

  @override
  State<GlowRings> createState() => _GlowRingsState();
}

class _GlowRingsState extends State<GlowRings> with SingleTickerProviderStateMixin {
  // One 30-second loop; each ring turns a different whole number of times in it.
  late final AnimationController _controller =
      AnimationController(vsync: this, duration: const Duration(seconds: 30));

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final reduceMotion = MediaQuery.of(context).disableAnimations;
    if (widget.animate && !reduceMotion) {
      if (!_controller.isAnimating) _controller.repeat();
    } else {
      _controller.stop();
    }
  }

  @override
  void dispose() {
    _controller.dispose(); // always free animation resources
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return SizedBox.square(
      dimension: widget.size,
      child: AnimatedBuilder(
        animation: _controller,
        builder: (context, _) => CustomPaint(painter: _RingsPainter(_controller.value)),
      ),
    );
  }
}

class _RingsPainter extends CustomPainter {
  _RingsPainter(this.t);

  final double t; // 0 → 1 over the loop

  // radius (share of half the size), arc length (share of a circle), colour, turns per loop
  static const _rings = [
    (radius: 0.90, sweep: 0.67, color: LyfeColors.lime, turns: 3.0),
    (radius: 0.62, sweep: 0.59, color: LyfeColors.violet, turns: -4.0),
    (radius: 0.35, sweep: 0.64, color: LyfeColors.cyan, turns: 5.0),
  ];

  @override
  void paint(Canvas canvas, Size size) {
    final center = size.center(Offset.zero);
    final half = size.shortestSide / 2;
    final stroke = size.shortestSide * 0.04;

    for (final ring in _rings) {
      final rect = Rect.fromCircle(center: center, radius: half * ring.radius - stroke);
      final start = t * 2 * math.pi * ring.turns - math.pi / 2;
      final sweep = 2 * math.pi * ring.sweep;

      final glow = Paint()
        ..color = ring.color.withValues(alpha: 0.55)
        ..style = PaintingStyle.stroke
        ..strokeWidth = stroke * 1.6
        ..strokeCap = StrokeCap.round
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 10);
      final line = Paint()
        ..color = ring.color
        ..style = PaintingStyle.stroke
        ..strokeWidth = stroke
        ..strokeCap = StrokeCap.round;

      canvas.drawArc(rect, start, sweep, false, glow);
      canvas.drawArc(rect, start, sweep, false, line);
    }

    // pulsing core
    final pulse = 1 + 0.12 * math.sin(t * 2 * math.pi * 11);
    final coreR = half * 0.12 * pulse;
    canvas.drawCircle(
      center,
      coreR * 1.6,
      Paint()
        ..color = LyfeColors.text.withValues(alpha: 0.5)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 14),
    );
    canvas.drawCircle(center, coreR, Paint()..color = LyfeColors.text);
  }

  @override
  bool shouldRepaint(_RingsPainter old) => old.t != t;
}

/// Small static version for headers.
class LyfeLogo extends StatelessWidget {
  const LyfeLogo({super.key, this.size = 30});

  final double size;

  @override
  Widget build(BuildContext context) =>
      GlowRings(size: size, animate: false);
}
