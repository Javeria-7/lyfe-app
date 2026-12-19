/// Cycle maths (simple, calendar-based). Guidance only, not for contraception.

enum CyclePhase { period, follicular, ovulation, luteal }

class CycleStatus {
  const CycleStatus({
    required this.day,
    required this.length,
    required this.phase,
    required this.nextStart,
    required this.daysUntilNext,
    required this.isLate,
    required this.seeDoctor,
  });

  final int day; // day 1 = first day of the period
  final int length; // average cycle length used
  final CyclePhase phase;
  final DateTime nextStart;
  final int daysUntilNext; // negative when late
  final bool isLate; // more than 7 days past the expected date
  final bool seeDoctor; // no period for 90+ days
}

DateTime _d(DateTime t) => DateTime(t.year, t.month, t.day);

/// Average of the user's own cycles (only sensible 20–45 day gaps), else the setting, else 28.
int averageLength(List<DateTime> starts, {int? setting}) {
  final s = starts.map(_d).toList()..sort();
  final gaps = <int>[
    for (var i = 1; i < s.length; i++) s[i].difference(s[i - 1]).inDays,
  ].where((g) => g >= 20 && g <= 45).toList();
  if (gaps.isNotEmpty) return (gaps.reduce((a, b) => a + b) / gaps.length).round();
  return setting ?? 28;
}

CycleStatus? computeCycle(List<DateTime> starts, {int? setting, DateTime? today, int periodDays = 5}) {
  if (starts.isEmpty) return null;
  final now = _d(today ?? DateTime.now());
  final sorted = starts.map(_d).toList()..sort();
  final last = sorted.last;
  final len = averageLength(sorted, setting: setting);
  final day = now.difference(last).inDays + 1;

  // Ovulation is usually about 14 days before the next period.
  final ovulationDay = len - 14;
  final phase = day <= periodDays
      ? CyclePhase.period
      : day < ovulationDay - 1
          ? CyclePhase.follicular
          : day <= ovulationDay + 1
              ? CyclePhase.ovulation
              : CyclePhase.luteal;

  final next = last.add(Duration(days: len));
  final until = next.difference(now).inDays;
  return CycleStatus(
    day: day,
    length: len,
    phase: phase,
    nextStart: next,
    daysUntilNext: until,
    isLate: until < -7,
    seeDoctor: day > 90,
  );
}

String phaseName(CyclePhase p) => switch (p) {
      CyclePhase.period => 'period',
      CyclePhase.follicular => 'follicular',
      CyclePhase.ovulation => 'ovulation',
      CyclePhase.luteal => 'luteal',
    };

/// Gentle, general tips for each phase (not medical advice).
String phaseTip(CyclePhase p) => switch (p) {
      CyclePhase.period =>
        'Go easy: rest more if you need it, and add iron-rich foods like daal, chana and leafy greens.',
      CyclePhase.follicular =>
        'Energy is often higher now, a good time for your harder workouts.',
      CyclePhase.ovulation =>
        'Many people feel strong and social now. Keep water and protein up.',
      CyclePhase.luteal =>
        'Cravings and bloating are common. Gentle workouts, steady meals and good sleep help.',
    };


/// One period: when it started (date + time), when it ended, and flow.
class PeriodEntry {
  const PeriodEntry({required this.id, required this.start, this.end, this.flow});

  final int id;
  final DateTime start; // local time
  final DateTime? end; // null = still going (or not logged)
  final String? flow; // spotting | light | medium | heavy

  factory PeriodEntry.fromRow(Map<String, dynamic> r) => PeriodEntry(
        id: (r['id'] as num).toInt(),
        start: r['started_at'] != null
            ? DateTime.parse(r['started_at'] as String).toLocal()
            : DateTime.parse(r['start_date'] as String).add(const Duration(hours: 12)),
        end: r['ended_at'] == null ? null : DateTime.parse(r['ended_at'] as String).toLocal(),
        flow: r['flow'] as String?,
      );

  /// Days counted like people do: started Mon night, ended Fri morning = 5 days.
  int? get days => end == null
      ? null
      : DateTime(end!.year, end!.month, end!.day)
              .difference(DateTime(start.year, start.month, start.day))
              .inDays +
          1;

  /// Still going if no end was logged and it started in the last 10 days.
  bool isOngoing(DateTime now) => end == null && now.difference(start).inDays < 10;
}

/// Average period length from periods that have an end, else 5.
int averagePeriodDays(List<PeriodEntry> periods) {
  final d = [for (final p in periods) if (p.days != null && p.days! >= 1 && p.days! <= 12) p.days!];
  return d.isEmpty ? 5 : (d.reduce((a, b) => a + b) / d.length).round();
}

/// "morning", "afternoon", "evening" or "night", from the hour.
String timeOfDay(DateTime t) => t.hour >= 5 && t.hour < 12
    ? 'morning'
    : t.hour >= 12 && t.hour < 17
        ? 'afternoon'
        : t.hour >= 17 && t.hour < 21
            ? 'evening'
            : 'night';

const _months = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];

/// e.g. "12 Dec, night (11:40 pm)"
String friendlyWhen(DateTime t) {
  final h = t.hour % 12 == 0 ? 12 : t.hour % 12;
  final m = t.minute.toString().padLeft(2, '0');
  return '${t.day} ${_months[t.month - 1]}, ${timeOfDay(t)} ($h:$m ${t.hour < 12 ? 'am' : 'pm'})';
}
