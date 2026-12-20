import 'package:supabase_flutter/supabase_flutter.dart';

import '../nutrients/nutrients.dart';
import '../onboarding/nutrition_plan.dart';
import '../onboarding/onboarding_data.dart';
import '../rhythm/checkin.dart' show dayKey;
import 'focus.dart';

class FocusData {
  const FocusData({required this.focus, required this.inputs, required this.suspects, required this.bloatedDays});
  final Set<String> focus;
  final FocusInputs inputs;
  final List<({String food, int bloatedDays})> suspects;
  final int bloatedDays; // in the last 30 days
}

class FocusRepository {
  SupabaseClient get _db => Supabase.instance.client;

  static const _notStrength = {'walk', 'yoga', 'stretch', 'rest', 'cardio', 'dance', 'sports'};

  Future<FocusData> load() async {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    String utc(DateTime d) => d.toUtc().toIso8601String();
    final tomorrow = today.add(const Duration(days: 1));
    final monthAgo = today.subtract(const Duration(days: 30));

    final r = await Future.wait<Object?>([
      _db.from('profiles').select().eq('id', _db.auth.currentUser!.id).single(),
      _db
          .from('food_logs')
          .select('name, tag, kcal, protein_g, eaten_at, ${nutrientKeys.join(', ')}')
          .gte('eaten_at', utc(monthAgo))
          .lt('eaten_at', utc(tomorrow)),
      _db.from('water_logs').select('ml').gte('logged_at', utc(today)).lt('logged_at', utc(tomorrow)),
      _db.from('daily_checkins').select().gte('day', dayKey(monthAgo)).lte('day', dayKey(today)),
      _db.from('workout_logs').select('kind').gte('logged_at', utc(today.subtract(const Duration(days: 6)))),
    ]);

    final row = r[0] as Map<String, dynamic>;
    final profile = OnboardingData.fromProfileRow(row);
    final plan = computePlan(profile);
    final focus = {...((row['focus_areas'] as List?) ?? const []).cast<String>()};

    final logs = (r[1] as List).cast<Map<String, dynamic>>();
    DateTime dayOf(Map<String, dynamic> l) {
      final t = DateTime.parse(l['eaten_at'] as String).toLocal();
      return DateTime(t.year, t.month, t.day);
    }

    final todayLogs = logs.where((l) => dayOf(l) == today).toList();
    final checkins = (r[3] as List).cast<Map<String, dynamic>>();
    final todayCheckin = checkins.where((c) => c['day'] == dayKey(today)).firstOrNull;

    // bloating patterns over the month
    final bloatingByDay = <DateTime, int>{
      for (final c in checkins)
        if (c['bloating'] is num) DateTime.parse(c['day'] as String): (c['bloating'] as num).toInt(),
    };
    final foodsByDay = <DateTime, Set<String>>{};
    for (final l in logs) {
      foodsByDay.putIfAbsent(dayOf(l), () => {}).add((l['name'] as String? ?? '').toLowerCase());
    }

    double sum(Iterable<Map<String, dynamic>> rows, String k) =>
        rows.fold(0.0, (s, x) => s + ((x[k] as num?)?.toDouble() ?? 0));

    final inputs = FocusInputs(
      totals: sumLogs(todayLogs),
      targets: dailyTargets(sex: profile.sex, age: profile.age ?? 25, plan: plan),
      proteinG: sum(todayLogs, 'protein_g'),
      proteinTarget: plan.proteinG.toDouble(),
      kcal: sum(todayLogs, 'kcal'),
      kcalTarget: plan.calories.toDouble(),
      waterMl: sum((r[2] as List).cast<Map<String, dynamic>>(), 'ml').round(),
      waterTarget: waterTargetMl(profile.sex),
      steps: (todayCheckin?['steps'] as num?)?.toInt(),
      stepsGoal: (row['steps_goal'] as num?)?.toInt() ?? 7000,
      sleepHours: (todayCheckin?['sleep_hours'] as num?)?.toDouble(),
      bloating: (todayCheckin?['bloating'] as num?)?.toInt(),
      strengthThisWeek: (r[4] as List).where((w) => !_notStrength.contains((w as Map)['kind'])).length,
    );

    return FocusData(
      focus: focus,
      inputs: inputs,
      suspects: bloatingSuspects(bloatingByDay: bloatingByDay, foodsByDay: foodsByDay),
      bloatedDays: bloatingByDay.values.where((v) => v >= 2).length,
    );
  }

  Future<void> saveFocus(Set<String> focus) =>
      _db.from('profiles').update({'focus_areas': focus.toList()}).eq('id', _db.auth.currentUser!.id);
}
