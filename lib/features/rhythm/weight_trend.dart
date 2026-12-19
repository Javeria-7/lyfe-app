/// Weight maths, kept separate from screens so it can be tested.

class WeightPoint {
  const WeightPoint(this.date, this.kg);
  final DateTime date;
  final double kg;
}

/// Smooth "real" trend: each day moves 10% towards the new weigh-in.
/// Daily weigh-ins jump around (water, salt, food in the stomach), the trend doesn't.
List<double> trendLine(List<WeightPoint> oldestFirst, {double smoothing = 0.1}) {
  final out = <double>[];
  for (final p in oldestFirst) {
    out.add(out.isEmpty ? p.kg : out.last + smoothing * (p.kg - out.last));
  }
  return out;
}

/// Trend change over the last ~2 weeks, or null if there isn't enough data yet.
double? recentChange(List<WeightPoint> oldestFirst, {int days = 14}) {
  if (oldestFirst.length < 3) return null;
  final trend = trendLine(oldestFirst);
  final cutoff = oldestFirst.last.date.subtract(Duration(days: days));
  final startIndex = oldestFirst.indexWhere((p) => !p.date.isBefore(cutoff));
  if (startIndex < 0 || startIndex >= trend.length - 1) return null;
  return trend.last - trend[startIndex];
}

class WaterWeightAlert {
  const WaterWeightAlert(this.jumpKg, this.reasons);
  final double jumpKg;
  final List<String> reasons;
}

/// A big overnight jump is almost never fat. Look at yesterday for likely causes.
WaterWeightAlert? detectWaterWeight({
  required double latestKg,
  required double? previousKg,
  double sodiumYesterdayMg = 0,
  int sodiumLimitMg = 2000,
  double carbsYesterdayG = 0,
  int carbsTargetG = 0,
  String? workoutYesterday,
  bool cycleSync = false,
  double threshold = 0.8,
}) {
  if (previousKg == null) return null;
  final jump = latestKg - previousKg;
  if (jump < threshold) return null;

  final reasons = <String>[
    if (sodiumYesterdayMg > sodiumLimitMg * 0.8) 'salty food yesterday',
    if (carbsTargetG > 0 && carbsYesterdayG > carbsTargetG) 'extra carbs yesterday',
    if (workoutYesterday == 'legs' || workoutYesterday == 'full_body') 'muscle soreness after training',
    if (cycleSync) 'your cycle phase can hold water too',
  ];
  return WaterWeightAlert(jump, reasons);
}
