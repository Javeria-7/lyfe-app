import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../onboarding/nutrition_plan.dart';
import '../onboarding/onboarding_data.dart';
import 'nutrients.dart';

/// After something is logged: a gentle heads-up if a daily limit
/// (sugar, salt, saturated fat, caffeine) is now close or over. Never blocks.
Future<void> checkLimitsAfterLog(BuildContext context) async {
  final messenger = ScaffoldMessenger.of(context);
  final router = GoRouter.of(context);
  try {
    final db = Supabase.instance.client;
    final now = DateTime.now();
    final start = DateTime(now.year, now.month, now.day);
    final r = await Future.wait<Object?>([
      db.from('profiles').select().eq('id', db.auth.currentUser!.id).single(),
      db
          .from('food_logs')
          .select('tag, ${nutrientKeys.join(', ')}')
          .gte('eaten_at', start.toUtc().toIso8601String())
          .lt('eaten_at', start.add(const Duration(days: 1)).toUtc().toIso8601String()),
    ]);
    final profile = OnboardingData.fromProfileRow(r[0] as Map<String, dynamic>);
    final targets = dailyTargets(sex: profile.sex, age: profile.age ?? 25, plan: computePlan(profile));
    final totals = sumLogs((r[1] as List).cast<Map<String, dynamic>>());

    final message = limitMessage(totals, targets);
    if (message == null) return;
    messenger.showSnackBar(SnackBar(
      duration: const Duration(seconds: 7),
      content: Text(message),
      action: SnackBarAction(label: 'details', onPressed: () => router.go('/nutrients')),
    ));
  } catch (_) {
    // a missed heads-up is fine
  }
}

/// The most important limit message, or null when everything is fine.
String? limitMessage(Map<String, double> totals, Map<String, double> targets) {
  const help = {
    'sodium_mg': 'Drink water and keep the next meal less salty.',
    'sugar_g': 'Water or a fruit next time you crave something sweet.',
    'sat_fat_g': 'A lighter, less oily next meal balances it.',
    'caffeine_mg': 'Maybe skip the next chai or cold drink, especially near bedtime.',
  };
  String? close;
  for (final n in nutrients.where((n) => n.isLimit)) {
    final t = targets[n.key] ?? 0;
    if (t <= 0) continue;
    final a = totals[n.key] ?? 0;
    final shown = '${a.round()}/${t.round()} ${n.unit}';
    if (a > t) return '${n.emoji} ${n.label} is over today’s limit ($shown). ${help[n.key]}';
    if (a > t * 0.8) close ??= '${n.emoji} ${n.label} is close to today’s limit ($shown). ${help[n.key]}';
  }
  return close;
}
