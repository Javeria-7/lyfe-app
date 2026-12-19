import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../app/theme.dart';

/// The 80/20 idea: ~80% of calories from everyday food, ~20% room for treats.
/// Looks at the last 7 days, so one samosa never "ruins" anything.
class EightyTwenty {
  const EightyTwenty({required this.everydayKcal, required this.treatKcal, required this.treatRoomKcal});

  final double everydayKcal;
  final double treatKcal;
  final double treatRoomKcal; // treats still "allowed" this week

  double get total => everydayKcal + treatKcal;
  int get everydayPct => total <= 0 ? 100 : (everydayKcal / total * 100).round();

  static EightyTwenty from(List<Map<String, dynamic>> logs, {required int dailyCalories}) {
    var everyday = 0.0, treat = 0.0;
    for (final l in logs) {
      final k = (l['kcal'] as num?)?.toDouble() ?? 0;
      if (l['tag'] == 'treat') {
        treat += k;
      } else {
        everyday += k;
      }
    }
    final weeklyTreatRoom = dailyCalories * 7 * 0.2;
    return EightyTwenty(
      everydayKcal: everyday,
      treatKcal: treat,
      treatRoomKcal: (weeklyTreatRoom - treat).clamp(0, weeklyTreatRoom).toDouble(),
    );
  }

  String get message {
    if (total <= 0) return 'Log a few meals and your 80/20 balance shows here.';
    if (everydayPct >= 80) {
      return 'Nicely balanced 💜 You still have room for about ${treatRoomKcal.round()} kcal of treats this week.';
    }
    if (everydayPct >= 70) {
      return 'A bit treat-heavy this week. Your next meals with daal, eggs, chicken, sabzi or fruit bring it back.';
    }
    return 'Lots of treats this week. No guilt: add one everyday meal at a time and it balances out.';
  }
}

class EightyTwentyCard extends StatefulWidget {
  const EightyTwentyCard({super.key, required this.dailyCalories});

  final int dailyCalories;

  @override
  State<EightyTwentyCard> createState() => _EightyTwentyCardState();
}

class _EightyTwentyCardState extends State<EightyTwentyCard> {
  EightyTwenty? _data;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final now = DateTime.now();
      final start = DateTime(now.year, now.month, now.day).subtract(const Duration(days: 6));
      final rows = await Supabase.instance.client
          .from('food_logs')
          .select('kcal, tag')
          .gte('eaten_at', start.toUtc().toIso8601String());
      if (mounted) {
        setState(() => _data = EightyTwenty.from(List<Map<String, dynamic>>.from(rows),
            dailyCalories: widget.dailyCalories));
      }
    } catch (_) {
      // card just stays hidden
    }
  }

  @override
  Widget build(BuildContext context) {
    final d = _data;
    if (d == null) return const SizedBox.shrink();
    final pct = d.everydayPct;
    final good = pct >= 80;
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: LyfeColors.field,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Text('80/20 this week', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700)),
              const Spacer(),
              Text(d.total <= 0 ? '' : '$pct% everyday · ${100 - pct}% treats',
                  style: TextStyle(fontSize: 12, color: good ? LyfeColors.mint : const Color(0xFFFFC7A8))),
            ],
          ),
          const SizedBox(height: 8),
          ClipRRect(
            borderRadius: BorderRadius.circular(5),
            child: SizedBox(
              height: 10,
              child: Row(
                children: [
                  Expanded(flex: pct.clamp(1, 100), child: Container(color: LyfeColors.mint)),
                  if (pct < 100)
                    Expanded(flex: (100 - pct).clamp(1, 100), child: Container(color: LyfeColors.peach)),
                ],
              ),
            ),
          ),
          const SizedBox(height: 8),
          Text(d.message, style: const TextStyle(fontSize: 12, height: 1.4, color: LyfeColors.soft)),
        ],
      ),
    );
  }
}
