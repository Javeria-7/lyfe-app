import 'package:supabase_flutter/supabase_flutter.dart';

import '../onboarding/nutrition_plan.dart';
import '../onboarding/onboarding_data.dart';

/// What the Today screen shows, loaded in one go.
class TodaySnapshot {
  const TodaySnapshot({
    required this.firstName,
    required this.plan,
    required this.waterTargetMl,
    required this.kcal,
    required this.proteinG,
    required this.carbsG,
    required this.fatG,
    required this.sodiumMg,
    required this.foodCount,
    required this.waterMl,
    this.hideNumbers = false,
    this.ramadanMode = false,
    this.iftarTime,
    this.suhoorTime,
  });

  final bool hideNumbers;
  final bool ramadanMode;
  final String? iftarTime, suhoorTime;

  final String firstName;
  final NutritionPlan plan;
  final int waterTargetMl;
  final double kcal, proteinG, carbsG, fatG, sodiumMg;
  final int foodCount;
  final int waterMl;

  int get kcalLeft => (plan.calories - kcal).round();

  TodaySnapshot withWater(int ml) => TodaySnapshot(
        firstName: firstName,
        plan: plan,
        waterTargetMl: waterTargetMl,
        kcal: kcal,
        proteinG: proteinG,
        carbsG: carbsG,
        fatG: fatG,
        sodiumMg: sodiumMg,
        foodCount: foodCount,
        waterMl: ml,
        hideNumbers: hideNumbers,
        ramadanMode: ramadanMode,
        iftarTime: iftarTime,
        suhoorTime: suhoorTime,
      );
}

/// All database work for Today lives here, so the screen stays simple.
class TodayRepository {
  SupabaseClient get _db => Supabase.instance.client;

  /// Start and end of *today* on the phone's clock, as UTC times for the database.
  (String, String) _todayRange() {
    final now = DateTime.now();
    final start = DateTime(now.year, now.month, now.day);
    final end = start.add(const Duration(days: 1));
    return (start.toUtc().toIso8601String(), end.toUtc().toIso8601String());
  }

  /// "javeria.rjp@gmail.com" → "Javeria"
  static String firstNameFromEmail(String? email) {
    final local = (email ?? '').split('@').first;
    final word = local.split(RegExp(r'[._\-+0-9]')).firstWhere(
          (w) => w.isNotEmpty,
          orElse: () => 'there',
        );
    return word[0].toUpperCase() + word.substring(1).toLowerCase();
  }

  static double _sum(List<Map<String, dynamic>> rows, String key) =>
      rows.fold(0.0, (total, r) => total + ((r[key] as num?)?.toDouble() ?? 0));

  Future<TodaySnapshot> load() async {
    final user = _db.auth.currentUser!;
    final (start, end) = _todayRange();

    // Three requests at the same time (faster than one after another)
    final results = await Future.wait<Object?>([
      _db.from('profiles').select().eq('id', user.id).single(),
      _db
          .from('food_logs')
          .select('kcal, protein_g, carbs_g, fat_g, sodium_mg')
          .gte('eaten_at', start)
          .lt('eaten_at', end),
      _db.from('water_logs').select('ml').gte('logged_at', start).lt('logged_at', end),
    ]);

    final row = results[0] as Map<String, dynamic>;
    final profile = OnboardingData.fromProfileRow(row);
    final foods = (results[1] as List).cast<Map<String, dynamic>>();
    final water = (results[2] as List).cast<Map<String, dynamic>>();

    return TodaySnapshot(
      firstName: firstNameFromEmail(user.email),
      plan: computePlan(profile),
      waterTargetMl: waterTargetMl(profile.sex),
      kcal: _sum(foods, 'kcal'),
      proteinG: _sum(foods, 'protein_g'),
      carbsG: _sum(foods, 'carbs_g'),
      fatG: _sum(foods, 'fat_g'),
      sodiumMg: _sum(foods, 'sodium_mg'),
      foodCount: foods.length,
      waterMl: _sum(water, 'ml').round(),
      hideNumbers: row['hide_numbers'] as bool? ?? false,
      ramadanMode: row['ramadan_mode'] as bool? ?? false,
      iftarTime: row['iftar_time'] as String?,
      suhoorTime: row['suhoor_time'] as String?,
    );
  }

  Future<void> addWater(int ml) => _db.from('water_logs').insert({'ml': ml});

  /// Undo: removes today's most recent water entry. Returns its ml (0 if none).
  Future<int> removeLastWater() async {
    final now = DateTime.now();
    final start = DateTime(now.year, now.month, now.day).toUtc().toIso8601String();
    final last = await _db
        .from('water_logs')
        .select('id, ml')
        .gte('logged_at', start)
        .order('logged_at', ascending: false)
        .limit(1)
        .maybeSingle();
    if (last == null) return 0;
    await _db.from('water_logs').delete().eq('id', last['id'] as int);
    return (last['ml'] as num).toInt();
  }
}
