/// Weekly summary maths (kept separate so it can be tested).

class DayTotals {
  DayTotals();
  double kcal = 0;
  double sodiumMg = 0;
  double treatKcal = 0;
  double taggedKcal = 0;
}

class WeeklySummary {
  const WeeklySummary({
    required this.daysLogged,
    required this.avgKcal,
    required this.sodiumOverDays,
    required this.score8020,
    required this.avgWaterGlasses,
    required this.workouts,
    required this.weightChange,
  });

  final int daysLogged;
  final int avgKcal; // average on days with food logged
  final int sodiumOverDays;
  final int? score8020; // % nourishing/balanced, null if nothing tagged
  final double avgWaterGlasses; // per day over 7 days
  final int workouts; // not counting rest days
  final double? weightChange; // last weigh-in minus first this week
}

WeeklySummary summarise({
  required List<Map<String, dynamic>> foods, // eaten_at, kcal, sodium_mg, tag
  required List<Map<String, dynamic>> water, // ml
  required List<String> workoutKinds,
  required List<double> weightsOldestFirst,
  required int sodiumLimitMg,
}) {
  final byDay = <String, DayTotals>{};
  for (final f in foods) {
    final local = DateTime.parse(f['eaten_at'] as String).toLocal(); // group by the user's own day
    final day = '${local.year}-${local.month}-${local.day}';
    final t = byDay.putIfAbsent(day, DayTotals.new);
    final kcal = (f['kcal'] as num?)?.toDouble() ?? 0;
    t.kcal += kcal;
    t.sodiumMg += (f['sodium_mg'] as num?)?.toDouble() ?? 0;
    final tag = f['tag'] as String?;
    if (tag != null) {
      t.taggedKcal += kcal;
      if (tag == 'treat') t.treatKcal += kcal;
    }
  }

  final days = byDay.values.toList();
  final tagged = days.fold(0.0, (a, d) => a + d.taggedKcal);
  final treats = days.fold(0.0, (a, d) => a + d.treatKcal);
  final waterMl = water.fold(0.0, (a, w) => a + ((w['ml'] as num?)?.toDouble() ?? 0));

  return WeeklySummary(
    daysLogged: days.length,
    avgKcal: days.isEmpty ? 0 : (days.fold(0.0, (a, d) => a + d.kcal) / days.length).round(),
    sodiumOverDays: days.where((d) => d.sodiumMg > sodiumLimitMg).length,
    score8020: tagged <= 0 ? null : (100 * (tagged - treats) / tagged).round(),
    avgWaterGlasses: waterMl / 250 / 7,
    workouts: workoutKinds.where((k) => k != 'rest').length,
    weightChange: weightsOldestFirst.length < 2
        ? null
        : weightsOldestFirst.last - weightsOldestFirst.first,
  );
}
