import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../app/theme.dart';

/// Big glowing ring: how much of today's calories are used.
class CalorieRing extends StatelessWidget {
  const CalorieRing({
    super.key,
    required this.eaten,
    required this.target,
    this.size = 170,
    this.hideNumbers = false,
  });

  final double eaten;
  final int target;
  final double size;
  final bool hideNumbers; // show % instead of calories

  @override
  Widget build(BuildContext context) {
    final progress = target <= 0 ? 0.0 : (eaten / target).clamp(0.0, 1.0);
    final left = (target - eaten).round();
    final over = left < 0;

    return Semantics(
      label: over
          ? '${-left} calories over today\'s target'
          : '$left of $target calories left today',
      child: SizedBox.square(
        dimension: size,
        child: TweenAnimationBuilder<double>(
          tween: Tween(begin: 0, end: progress),
          duration: const Duration(milliseconds: 900),
          curve: Curves.easeOutCubic,
          builder: (context, value, _) => CustomPaint(
            painter: _RingPainter(value, over ? LyfeColors.peach : LyfeColors.cyan),
            child: Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(hideNumbers ? '${(value * 100).round()}%' : '${left.abs()}',
                      style: lyfeDisplay(40)),
                  const SizedBox(height: 4),
                  Text(
                      hideNumbers
                          ? "of today's plan"
                          : over
                              ? 'kcal over'
                              : 'kcal left today',
                      style: const TextStyle(fontSize: 13, color: LyfeColors.muted)),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _RingPainter extends CustomPainter {
  _RingPainter(this.progress, this.color);

  final double progress;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final stroke = size.width * 0.08;
    final rect = Rect.fromCircle(
        center: size.center(Offset.zero), radius: size.width / 2 - stroke);
    canvas.drawArc(rect, 0, 2 * math.pi, false,
        Paint()
          ..color = const Color(0xFF221C2E)
          ..style = PaintingStyle.stroke
          ..strokeWidth = stroke);
    if (progress <= 0) return;
    final sweep = 2 * math.pi * progress;
    canvas.drawArc(rect, -math.pi / 2, sweep, false,
        Paint()
          ..color = color.withValues(alpha: 0.6)
          ..style = PaintingStyle.stroke
          ..strokeWidth = stroke * 1.4
          ..strokeCap = StrokeCap.round
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 8));
    canvas.drawArc(rect, -math.pi / 2, sweep, false,
        Paint()
          ..color = color
          ..style = PaintingStyle.stroke
          ..strokeWidth = stroke
          ..strokeCap = StrokeCap.round);
  }

  @override
  bool shouldRepaint(_RingPainter old) => old.progress != progress || old.color != color;
}

/// Small labelled progress bar (protein / carbs / fat).
class MacroBar extends StatelessWidget {
  const MacroBar({
    super.key,
    required this.label,
    required this.value,
    required this.target,
    required this.color,
    this.hideNumbers = false,
  });

  final String label;
  final double value;
  final int target;
  final Color color;
  final bool hideNumbers;

  @override
  Widget build(BuildContext context) {
    final p = target <= 0 ? 0.0 : (value / target).clamp(0.0, 1.0);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Text(label, style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700)),
            const Spacer(),
            if (!hideNumbers)
              Text('${value.round()}/$target',
                  style: const TextStyle(fontSize: 12, color: LyfeColors.muted)),
          ],
        ),
        const SizedBox(height: 6),
        ClipRRect(
          borderRadius: BorderRadius.circular(3),
          child: LinearProgressIndicator(
            value: p,
            minHeight: 6,
            backgroundColor: const Color(0xFF221C2E),
            valueColor: AlwaysStoppedAnimation(color),
          ),
        ),
      ],
    );
  }
}

/// Rounded info tile (label, big line, small coloured note).
class InfoTile extends StatelessWidget {
  const InfoTile({
    super.key,
    required this.label,
    required this.value,
    required this.note,
    this.noteColor = LyfeColors.muted,
    this.onTap,
  });

  final String label;
  final String value;
  final String note;
  final Color noteColor;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: LyfeColors.surface,
      borderRadius: BorderRadius.circular(20),
      child: InkWell(
        borderRadius: BorderRadius.circular(20),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(label, style: const TextStyle(fontSize: 12, color: LyfeColors.muted)),
              const SizedBox(height: 4),
              Text(value, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
              const SizedBox(height: 2),
              Text(note, style: TextStyle(fontSize: 12, color: noteColor)),
            ],
          ),
        ),
      ),
    );
  }
}

/// Water bar with a one-tap "+ glass" button.
class WaterCard extends StatelessWidget {
  const WaterCard({
    super.key,
    required this.ml,
    required this.targetMl,
    required this.onAdd,
    this.onOpen,
    this.busy = false,
  });

  final int ml;
  final int targetMl;
  final VoidCallback onAdd; // + button: one 250 ml glass
  final VoidCallback? onOpen; // tap the card: exact ml, bottle sizes, undo
  final bool busy;

  static const glassMl = 250;

  @override
  Widget build(BuildContext context) {
    final glasses = ml ~/ glassMl;
    final targetGlasses = (targetMl / glassMl).round();
    final p = targetMl <= 0 ? 0.0 : (ml / targetMl).clamp(0.0, 1.0);

    return Material(
      color: const Color(0xFF13282B),
      borderRadius: BorderRadius.circular(20),
      child: InkWell(
      borderRadius: BorderRadius.circular(20),
      onTap: onOpen,
      child: Padding(
      padding: const EdgeInsets.fromLTRB(14, 12, 12, 12),
      child: Row(
        children: [
          const Icon(Icons.water_drop_outlined, color: LyfeColors.cyan),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    const Text('water', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700)),
                    const Spacer(),
                    Text('$ml / $targetMl ml · $glasses of $targetGlasses glasses',
                        style: const TextStyle(fontSize: 12, color: Color(0xFF9DF0F5))),
                  ],
                ),
                const SizedBox(height: 6),
                ClipRRect(
                  borderRadius: BorderRadius.circular(4),
                  child: LinearProgressIndicator(
                    value: p,
                    minHeight: 8,
                    backgroundColor: const Color(0xFF23434A),
                    valueColor: const AlwaysStoppedAnimation(LyfeColors.cyan),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 12),
          SizedBox(
            width: 44,
            height: 44,
            child: IconButton.filled(
              tooltip: 'Add a glass of water',
              onPressed: busy ? null : onAdd,
              style: IconButton.styleFrom(
                backgroundColor: LyfeColors.cyan,
                foregroundColor: LyfeColors.bgDeep,
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
              ),
              icon: const Icon(Icons.add_rounded),
            ),
          ),
        ],
      ),
      ),
      ),
    );
  }
}
