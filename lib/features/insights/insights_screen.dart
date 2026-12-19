import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../app/theme.dart';
import '../../widgets/step_progress.dart';
import '../onboarding/nutrition_plan.dart';
import '../onboarding/onboarding_data.dart';
import 'weekly_insights.dart';

/// Weekly insights: last 7 days at a glance, with gentle pattern notes.
class InsightsScreen extends StatefulWidget {
  const InsightsScreen({super.key});

  @override
  State<InsightsScreen> createState() => _InsightsScreenState();
}

class _InsightsScreenState extends State<InsightsScreen> {
  SupabaseClient get _db => Supabase.instance.client;
  WeeklySummary? _summary;
  NutritionPlan? _plan;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final now = DateTime.now();
      final start = DateTime(now.year, now.month, now.day)
          .subtract(const Duration(days: 6))
          .toUtc()
          .toIso8601String();
      final r = await Future.wait<Object?>([
        _db.from('food_logs').select('eaten_at, kcal, sodium_mg, tag').gte('eaten_at', start),
        _db.from('water_logs').select('ml').gte('logged_at', start),
        _db.from('workout_logs').select('kind').gte('logged_at', start),
        _db.from('weight_logs').select('kg').gte('logged_at', start).order('logged_at'),
        _db.from('profiles').select().eq('id', _db.auth.currentUser!.id).single(),
      ]);
      final plan = computePlan(OnboardingData.fromProfileRow(r[4] as Map<String, dynamic>));
      final summary = summarise(
        foods: (r[0] as List).cast<Map<String, dynamic>>(),
        water: (r[1] as List).cast<Map<String, dynamic>>(),
        workoutKinds: (r[2] as List).map((w) => (w as Map)['kind'] as String).toList(),
        weightsOldestFirst: (r[3] as List).map((w) => ((w as Map)['kg'] as num).toDouble()).toList(),
        sodiumLimitMg: plan.sodiumLimitMg,
      );
      if (mounted) setState(() {
        _plan = plan;
        _summary = summary;
      });
    } catch (_) {
      if (mounted) setState(() => _error = "Couldn't load your week. Check your internet.");
    }
  }

  /// Plain-language notes based on the numbers.
  List<String> _notes(WeeklySummary s, NutritionPlan plan) => [
        if (s.daysLogged < 4) 'Log on more days for sharper insights. Quick notes make it fast.',
        if (s.sodiumOverDays >= 2)
          'Sodium went over your limit on ${s.sodiumOverDays} days. Instant noodles, chips and '
              'pickles are common sources.',
        if (s.score8020 != null && s.score8020! < 75)
          'Treats were more than 25% this week. No guilt, just aim for one more nourishing meal a day.',
        if (s.score8020 != null && s.score8020! >= 80) 'You hit your 80/20 balance. Nice!',
        if (s.avgWaterGlasses < 6) 'Water is low. Try one glass with every meal.',
        if (s.daysLogged >= 3 && s.avgKcal < plan.calories * 0.7)
          "You're eating well under your plan on logged days. Make sure you're fuelling enough.",
        if (s.workouts >= 3) '${s.workouts} workouts this week. Consistency wins.',
      ];

  Widget _stat(String label, String value, String note, Color color) => Expanded(
        child: Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(color: LyfeColors.surface, borderRadius: BorderRadius.circular(20)),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(label, style: const TextStyle(fontSize: 12, color: LyfeColors.muted)),
              const SizedBox(height: 4),
              Text(value, style: lyfeDisplay(22, color: color)),
              Text(note, style: const TextStyle(fontSize: 11, color: LyfeColors.muted)),
            ],
          ),
        ),
      );

  @override
  Widget build(BuildContext context) {
    final s = _summary, plan = _plan;
    return Scaffold(
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 32),
          children: [
            Row(
              children: [
                LyfeBackButton(onPressed: () => context.go('/today')),
                const SizedBox(width: 12),
                Text('your week', style: lyfeDisplay(26)),
              ],
            ),
            const SizedBox(height: 18),
            if (_error != null)
              Text(_error!, style: const TextStyle(color: LyfeColors.soft))
            else if (s == null || plan == null)
              const Padding(padding: EdgeInsets.only(top: 60), child: Center(child: CircularProgressIndicator()))
            else ...[
              Row(children: [
                _stat('80/20 score', s.score8020 == null ? '–' : '${s.score8020}%',
                    'nourishing share', LyfeColors.mint),
                const SizedBox(width: 10),
                _stat('days logged', '${s.daysLogged}/7', 'keep it going', LyfeColors.lavender),
              ]),
              const SizedBox(height: 10),
              Row(children: [
                _stat('avg calories', s.daysLogged == 0 ? '–' : '${s.avgKcal}',
                    'plan: ${plan.calories}', LyfeColors.cyan),
                const SizedBox(width: 10),
                _stat('salty days', '${s.sodiumOverDays}', 'over ${plan.sodiumLimitMg} mg',
                    s.sodiumOverDays > 1 ? LyfeColors.peach : LyfeColors.mint),
              ]),
              const SizedBox(height: 10),
              Row(children: [
                _stat('water', s.avgWaterGlasses.toStringAsFixed(1), 'glasses a day', LyfeColors.cyan),
                const SizedBox(width: 10),
                _stat('workouts', '${s.workouts}',
                    s.weightChange == null
                        ? 'this week'
                        : 'weight ${s.weightChange! >= 0 ? '+' : ''}${s.weightChange!.toStringAsFixed(1)} kg',
                    LyfeColors.lime),
              ]),
              const SizedBox(height: 18),
              Text('what we noticed', style: lyfeDisplay(18)),
              const SizedBox(height: 8),
              for (final note in _notes(s, plan))
                Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: Container(
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      border: Border.all(color: const Color(0xFF2E2640)),
                      borderRadius: BorderRadius.circular(18),
                    ),
                    child: Text(note, style: const TextStyle(fontSize: 13, height: 1.45)),
                  ),
                ),
            ],
          ],
        ),
      ),
    );
  }
}
