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

CycleStatus? computeCycle(List<DateTime> starts, {int? setting, DateTime? today}) {
  if (starts.isEmpty) return null;
  final now = _d(today ?? DateTime.now());
  final sorted = starts.map(_d).toList()..sort();
  final last = sorted.last;
  final len = averageLength(sorted, setting: setting);
  final day = now.difference(last).inDays + 1;

  // Ovulation is usually about 14 days before the next period.
  final ovulationDay = len - 14;
  final phase = day <= 5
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
