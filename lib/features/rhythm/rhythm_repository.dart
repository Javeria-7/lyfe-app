import 'package:supabase_flutter/supabase_flutter.dart';

import '../onboarding/nutrition_plan.dart';
import '../onboarding/onboarding_data.dart';
import 'weight_trend.dart';

class Exercise {
  Exercise({this.name = '', this.sets = 3, this.reps = 10, this.kg});
  String name;
  int sets;
  int reps;
  double? kg;

  Map<String, dynamic> toJson() => {'name': name, 'sets': sets, 'reps': reps, 'kg': kg};

  factory Exercise.fromJson(Map<String, dynamic> j) => Exercise(
        name: j['name'] as String? ?? '',
        sets: (j['sets'] as num?)?.toInt() ?? 3,
        reps: (j['reps'] as num?)?.toInt() ?? 10,
        kg: (j['kg'] as num?)?.toDouble(),
      );
}

class WorkoutEntry {
  const WorkoutEntry(this.date, this.kind, this.durationMin);
  final DateTime date;
  final String kind;
  final int? durationMin;
}

class RhythmData {
  const RhythmData({
    required this.weights,
    required this.workouts,
    this.alert,
    this.cycleSync = false,
    this.cycleLength,
  });
  final List<WeightPoint> weights; // oldest first, last 60 days
  final List<WorkoutEntry> workouts; // this week
  final WaterWeightAlert? alert;
  final bool cycleSync;
  final int? cycleLength;
}

class RhythmRepository {
  SupabaseClient get _db => Supabase.instance.client;

  static DateTime _day(DateTime t) => DateTime(t.year, t.month, t.day);
  static String _utc(DateTime t) => t.toUtc().toIso8601String();

  Future<RhythmData> load() async {
    final now = DateTime.now();
    final today = _day(now);
    final yesterday = today.subtract(const Duration(days: 1));
    final monday = today.subtract(Duration(days: today.weekday - 1));

    final r = await Future.wait<Object?>([
      _db.from('weight_logs').select('kg, logged_at')
          .gte('logged_at', _utc(today.subtract(const Duration(days: 60))))
          .order('logged_at'),
      _db.from('workout_logs').select('kind, duration_min, logged_at')
          .gte('logged_at', _utc(monday.isBefore(yesterday) ? monday : yesterday))
          .order('logged_at'),
      _db.from('food_logs').select('sodium_mg, carbs_g')
          .gte('eaten_at', _utc(yesterday)).lt('eaten_at', _utc(today)),
      _db.from('profiles').select().eq('id', _db.auth.currentUser!.id).single(),
    ]);

    final weights = (r[0] as List).cast<Map<String, dynamic>>().map((w) => WeightPoint(
        DateTime.parse(w['logged_at'] as String).toLocal(), (w['kg'] as num).toDouble())).toList();
    final allWorkouts = (r[1] as List).cast<Map<String, dynamic>>().map((w) => WorkoutEntry(
        DateTime.parse(w['logged_at'] as String).toLocal(),
        w['kind'] as String,
        (w['duration_min'] as num?)?.toInt())).toList();
    final foodsYesterday = (r[2] as List).cast<Map<String, dynamic>>();
    final profileRow = r[3] as Map<String, dynamic>;
    final profile = OnboardingData.fromProfileRow(profileRow);

    // Water-weight check: today's weigh-in vs the one before
    WaterWeightAlert? alert;
    if (weights.length >= 2 && _day(weights.last.date) == today) {
      final plan = computePlan(profile);
      double sum(String k) =>
          foodsYesterday.fold(0.0, (t, f) => t + ((f[k] as num?)?.toDouble() ?? 0));
      final workoutYesterday = allWorkouts
          .where((w) => _day(w.date) == yesterday)
          .map((w) => w.kind)
          .firstOrNull;
      alert = detectWaterWeight(
        latestKg: weights.last.kg,
        previousKg: weights[weights.length - 2].kg,
        sodiumYesterdayMg: sum('sodium_mg'),
        sodiumLimitMg: plan.sodiumLimitMg,
        carbsYesterdayG: sum('carbs_g'),
        carbsTargetG: plan.carbsG,
        workoutYesterday: workoutYesterday,
        cycleSync: profile.cycleSync,
      );
    }

    return RhythmData(
      weights: weights,
      workouts: allWorkouts.where((w) => !w.date.isBefore(monday)).toList(),
      alert: alert,
      cycleSync: profile.sex == 'female' && profile.cycleSync,
      cycleLength: (profileRow['cycle_length'] as num?)?.toInt(),
    );
  }

  Future<void> addWeight(double kg) => _db.from('weight_logs').insert({'kg': kg});

  Future<void> addWorkout({
    required String kind,
    String? place,
    int? durationMin,
    List<Exercise> exercises = const [],
  }) =>
      _db.from('workout_logs').insert({
        'kind': kind,
        if (place != null) 'place': place,
        'duration_min': durationMin,
        'exercises': exercises
            .where((e) => e.name.trim().isNotEmpty)
            .map((e) => e.toJson())
            .toList(),
      });

  /// "Copy last leg day": the exercises from the most recent workout of this kind.
  Future<List<Exercise>> lastExercises(String kind) async {
    final rows = await _db
        .from('workout_logs')
        .select('exercises')
        .eq('kind', kind)
        .order('logged_at', ascending: false)
        .limit(1);
    if (rows.isEmpty) return [];
    return ((rows.first['exercises'] as List?) ?? const [])
        .cast<Map<String, dynamic>>()
        .map(Exercise.fromJson)
        .toList();
  }
}
