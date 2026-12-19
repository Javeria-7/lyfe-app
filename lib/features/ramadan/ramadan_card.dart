import 'dart:async';

import 'package:flutter/material.dart';

import '../../app/theme.dart';

/// Tonight's iftar plan, adjusted to where the user breaks the fast.
List<(String time, String what)> ramadanPlan(String situation) => switch (situation) {
      'party' => const [
          ('at the azaan', '2â€“3 dates and a glass of water'),
          ('light snack', 'skipped tonight: the spread comes fast at parties'),
          ('from the spread', 'half your plate grills and salad, pick 1 fried favourite'),
          ('before sleep', 'water, spread out, not all at once'),
          ('suhoor', 'eggs or yogurt with whole-wheat roti, and water'),
        ],
      'out' => const [
          ('at the azaan', '2â€“3 dates and water (carry them with you)'),
          ('ordering', 'tikka, grilled or daal options; share the fried starters'),
          ('drinks', 'water or lassi over cold drinks'),
          ('suhoor', 'eggs or yogurt with whole-wheat roti, and water'),
        ],
      'work' => const [
          ('at the azaan', '2â€“3 dates and water at your desk'),
          ('on the way home', 'fruit or a small bowl of chana'),
          ('main meal', 'roti, salan or daal, salad, after a short gap'),
          ('suhoor', 'eggs or yogurt with whole-wheat roti, and water'),
        ],
      _ => const [
          ('at the azaan', '2â€“3 dates and a glass of water'),
          ('light snack', 'soup or fruit chaat, then pray'),
          ('main meal', 'about an hour later: roti, salan or daal, salad'),
          ('before sleep', 'water, spread out, not all at once'),
          ('suhoor', 'eggs or yogurt with whole-wheat roti, and water'),
        ],
    };

class RamadanCard extends StatefulWidget {
  const RamadanCard({super.key, this.iftarTime, this.suhoorTime});

  final String? iftarTime; // "18:12"
  final String? suhoorTime; // "04:58"

  @override
  State<RamadanCard> createState() => _RamadanCardState();
}

class _RamadanCardState extends State<RamadanCard> {
  String _situation = 'home';
  Timer? _tick;

  static const _situations = [
    ('home', 'at home'),
    ('party', 'iftar party'),
    ('out', 'dining out'),
    ('work', 'at work'),
    ('not_fasting', 'not fasting today'),
  ];

  @override
  void initState() {
    super.initState();
    // refresh the countdown every minute
    _tick = Timer.periodic(const Duration(minutes: 1), (_) => setState(() {}));
  }

  @override
  void dispose() {
    _tick?.cancel();
    super.dispose();
  }

  String? _countdown() {
    final parts = widget.iftarTime?.split(':');
    if (parts == null || parts.length != 2) return null;
    final now = DateTime.now();
    final iftar = DateTime(now.year, now.month, now.day, int.parse(parts[0]), int.parse(parts[1]));
    final left = iftar.difference(now);
    if (left.isNegative) return 'iftar time has passed Â· Ramadan Kareem';
    return 'iftar in ${left.inHours}h ${left.inMinutes % 60}m';
  }

  @override
  Widget build(BuildContext context) {
    final countdown = _countdown();
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(color: const Color(0xFF2A2119), borderRadius: BorderRadius.circular(24)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              const Icon(Icons.nightlight_round, color: Color(0xFFF2C27A)),
              const SizedBox(width: 8),
              Text('Ramadan mode', style: lyfeDisplay(18, color: const Color(0xFFFFD3BA))),
              const Spacer(),
              if (widget.suhoorTime != null)
                Text('suhoor ends ${widget.suhoorTime}',
                    style: const TextStyle(fontSize: 12, color: Color(0xFFD9C2B3))),
            ],
          ),
          if (countdown != null) ...[
            const SizedBox(height: 6),
            Text(countdown, style: const TextStyle(fontWeight: FontWeight.w700, color: Color(0xFFF2C27A))),
          ],
          const SizedBox(height: 10),
          const Text("where's iftar tonight?", style: TextStyle(fontSize: 12, color: Color(0xFFD9C2B3))),
          const SizedBox(height: 6),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              for (final (value, label) in _situations)
                ChoiceChip(
                  label: Text(label),
                  selected: _situation == value,
                  onSelected: (_) => setState(() => _situation = value),
                  showCheckmark: false,
                  selectedColor: const Color(0xFFF2C27A),
                  backgroundColor: const Color(0xFF3A2A1E),
                  side: BorderSide.none,
                  shape: const StadiumBorder(),
                  visualDensity: VisualDensity.compact,
                  labelStyle: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                      color: _situation == value ? LyfeColors.bgDeep : const Color(0xFFF0D9CB)),
                ),
            ],
          ),
          const SizedBox(height: 12),
          if (_situation == 'not_fasting')
            const Text(
              'Not fasting today (period, illness, travel)? Your normal plan applies. Eat and drink well.',
              style: TextStyle(fontSize: 13, height: 1.45, color: Color(0xFFF0D9CB)),
            )
          else
            for (final (time, what) in ramadanPlan(_situation))
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Padding(
                      padding: EdgeInsets.only(top: 5),
                      child: Icon(Icons.circle, size: 8, color: Color(0xFFF2C27A)),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text.rich(TextSpan(children: [
                        TextSpan(text: '$time: ',
                            style: const TextStyle(fontWeight: FontWeight.w700, color: Color(0xFFFFD3BA))),
                        TextSpan(text: what, style: const TextStyle(color: Color(0xFFF0D9CB))),
                      ]), style: const TextStyle(fontSize: 13, height: 1.4)),
                    ),
                  ],
                ),
              ),
          const Text('Pregnant, diabetic or on medication? Check with your doctor before fasting.',
              style: TextStyle(fontSize: 11, color: Color(0xFFD9C2B3))),
        ],
      ),
    );
  }
}

