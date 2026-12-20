import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../app/theme.dart';
import '../../widgets/step_progress.dart';
import '../onboarding/nutrition_plan.dart';
import '../onboarding/onboarding_data.dart';
import 'maintenance.dart';

/// "My maintenance": the formula guess, your REAL number from your own logs,
/// and safe daily targets built from it.
class MaintenanceScreen extends StatefulWidget {
  const MaintenanceScreen({super.key});

  @override
  State<MaintenanceScreen> createState() => _MaintenanceScreenState();
}

class _MaintenanceScreenState extends State<MaintenanceScreen> {
  SupabaseClient get _db => Supabase.instance.client;

  OnboardingData? _profile;
  ({int bmr, int estimate, int low, int high})? _formula;
  ({MaintenanceProgress progress, RealMaintenance? result})? _real;
  int? _currentTarget;
  String? _error;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final now = DateTime.now();
      final from = DateTime(now.year, now.month, now.day).subtract(const Duration(days: 28));
      final today = DateTime(now.year, now.month, now.day);
      final r = await Future.wait<Object?>([
        _db.from('profiles').select().eq('id', _db.auth.currentUser!.id).single(),
        _db
            .from('food_logs')
            .select('kcal, eaten_at')
            .gte('eaten_at', from.toUtc().toIso8601String())
            .lt('eaten_at', today.toUtc().toIso8601String()), // today isn't finished yet
        _db
            .from('weight_logs')
            .select('kg, logged_at')
            .gte('logged_at', from.toUtc().toIso8601String())
            .order('logged_at'),
      ]);
      final profile = OnboardingData.fromProfileRow(r[0] as Map<String, dynamic>);
      final formula = formulaMaintenance(profile);

      final byDay = <DateTime, double>{};
      for (final row in (r[1] as List).cast<Map<String, dynamic>>()) {
        final t = DateTime.parse(row['eaten_at'] as String).toLocal();
        final day = DateTime(t.year, t.month, t.day);
        byDay[day] = (byDay[day] ?? 0) + ((row['kcal'] as num?)?.toDouble() ?? 0);
      }
      final weighs = [
        for (final row in (r[2] as List).cast<Map<String, dynamic>>())
          Weigh(DateTime.parse(row['logged_at'] as String).toLocal(), (row['kg'] as num).toDouble())
      ];

      if (!mounted) return;
      setState(() {
        _profile = profile;
        _formula = formula;
        _currentTarget = computePlan(profile).calories;
        _real = realMaintenance(
          days: [for (final e in byDay.entries) DayIntake(e.key, e.value)],
          weighIns: weighs,
          formulaEstimate: formula.estimate,
        );
        _error = null;
      });
    } catch (_) {
      if (mounted) setState(() => _error = "Couldn't load. Check your profile is complete and pull to retry.");
    }
  }

  Future<void> _setTarget(int? kcal) async {
    setState(() => _saving = true);
    try {
      await _db.from('profiles').update({'calorie_target': kcal}).eq('id', _db.auth.currentUser!.id);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: Text(kcal == null
            ? 'Back to the formula target.'
            : 'Your daily target is now $kcal kcal. Macros updated too ✓'),
      ));
      await _load();
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
            content: Text("Couldn't save. Run the latest database step, then try again.")));
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Widget _card({required Widget child, Color? border}) => Container(
        width: double.infinity,
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: LyfeColors.surface,
          borderRadius: BorderRadius.circular(24),
          border: border == null ? null : Border.all(color: border.withValues(alpha: 0.5)),
        ),
        child: child,
      );

  static const _small = TextStyle(fontSize: 12, color: LyfeColors.muted, height: 1.4);

  @override
  Widget build(BuildContext context) {
    final p = _profile, f = _formula, real = _real;
    final r = real?.result;
    final bestMaintenance = r != null && r.warning == null && r.confidence != 'low' ? r.kcal : f?.estimate;

    return Scaffold(
      body: SafeArea(
        child: RefreshIndicator(
          onRefresh: _load,
          child: ListView(
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 32),
            children: [
              Row(children: [
                LyfeBackButton(onPressed: () => context.go('/today')),
                const SizedBox(width: 12),
                Text('my maintenance', style: lyfeDisplay(26)),
              ]),
              const SizedBox(height: 6),
              const Text('Maintenance = the calories that keep your weight the same.', style: _small),
              const SizedBox(height: 14),
              if (_error != null) Text(_error!, style: const TextStyle(color: LyfeColors.peach)),
              if (p == null && _error == null)
                const Padding(padding: EdgeInsets.only(top: 60), child: Center(child: CircularProgressIndicator())),
              if (p != null && f != null && real != null) ...[
                // ---- 1. formula estimate ----
                _card(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    const Text('1 · first estimate', style: TextStyle(fontSize: 12, color: LyfeColors.lavender)),
                    const SizedBox(height: 6),
                    Text('≈ ${f.estimate} kcal / day', style: lyfeDisplay(26)),
                    const SizedBox(height: 4),
                    Text('likely somewhere between ${f.low} and ${f.high}', style: const TextStyle(color: LyfeColors.soft)),
                    const SizedBox(height: 8),
                    Text(
                      'From your age, height, weight and activity (Mifflin-St Jeor). '
                      'Your body at complete rest uses about ${f.bmr} kcal. '
                      'Real people differ by ±10%, so step 2 finds YOUR number.',
                      style: _small,
                    ),
                  ]),
                ),
                const SizedBox(height: 12),

                // ---- 2. real maintenance ----
                _card(
                  border: r != null ? LyfeColors.lime : null,
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    const Text('2 · your real maintenance', style: TextStyle(fontSize: 12, color: LyfeColors.lime)),
                    const SizedBox(height: 6),
                    if (r == null) ...[
                      Text('learning your body… ${(real.progress.progress * 100).round()}%', style: lyfeDisplay(20)),
                      const SizedBox(height: 10),
                      ClipRRect(
                        borderRadius: BorderRadius.circular(5),
                        child: LinearProgressIndicator(
                          value: real.progress.progress,
                          minHeight: 9,
                          backgroundColor: LyfeColors.field,
                          valueColor: const AlwaysStoppedAnimation(LyfeColors.lime),
                        ),
                      ),
                      const SizedBox(height: 12),
                      _need('fully logged days', real.progress.loggedDays, MaintenanceProgress.needDays),
                      _need('weigh-ins', real.progress.weighIns, MaintenanceProgress.needWeighIns),
                      _need('days between first and last weigh-in', real.progress.spanDays,
                          MaintenanceProgress.needSpan),
                      const SizedBox(height: 8),
                      const Text(
                        'How it works: if you eat about the same and your weight trend stays flat, that IS your '
                        'maintenance. If you lose or gain, Lyfe works out the difference (1 kg ≈ 7,700 kcal).\n\n'
                        'Tips for an exact number: log everything (oil, chai, bites count), '
                        'weigh in the morning after the toilet, before eating, 2–3 times a week.',
                        style: _small,
                      ),
                    ] else ...[
                      Text('≈ ${r.kcal} kcal / day', style: lyfeDisplay(26)),
                      const SizedBox(height: 4),
                      Text(
                        'confidence: ${r.confidence} · ${r.loggedDays} logged days · ${r.weighIns} weigh-ins',
                        style: const TextStyle(color: LyfeColors.soft, fontSize: 13),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        'You ate about ${r.avgIntake} kcal a day and your weight '
                        '${r.kgPerWeek.abs() < 0.05 ? 'stayed about the same' : '${r.kgPerWeek > 0 ? 'went up' : 'went down'} '
                            '${r.kgPerWeek.abs().toStringAsFixed(2)} kg a week'} '
                        'over ${r.windowDays} days.',
                        style: _small,
                      ),
                      if (r.warning != null) ...[
                        const SizedBox(height: 8),
                        Text('⚠ ${r.warning}', style: const TextStyle(fontSize: 12, color: LyfeColors.peach, height: 1.4)),
                      ],
                      if (p.sex == 'female') ...[
                        const SizedBox(height: 8),
                        const Text(
                          'Water weight changes during your cycle (often +0.5–2 kg before a period), '
                          'so 3–4 weeks of data gives the fairest number.',
                          style: _small,
                        ),
                      ],
                    ],
                  ]),
                ),
                const SizedBox(height: 12),

                // ---- 3. safe targets ----
                _card(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    const Text('3 · safe daily targets', style: TextStyle(fontSize: 12, color: LyfeColors.pink)),
                    const SizedBox(height: 4),
                    Text(
                      'Built from ${r != null && bestMaintenance == r.kcal ? 'your real maintenance' : 'your first estimate'} '
                      '($bestMaintenance kcal). Never below ${safeFloor(p.sex)} kcal.',
                      style: _small,
                    ),
                    const SizedBox(height: 10),
                    for (final t in safeTargets(bestMaintenance!, p.sex))
                      Padding(
                        padding: const EdgeInsets.only(bottom: 8),
                        child: Material(
                          color: _currentTarget == t.kcal && p.calorieTarget != null
                              ? LyfeColors.violet.withValues(alpha: 0.25)
                              : LyfeColors.field,
                          borderRadius: BorderRadius.circular(16),
                          child: InkWell(
                            borderRadius: BorderRadius.circular(16),
                            onTap: _saving ? null : () => _confirm(t.label, t.kcal),
                            child: Padding(
                              padding: const EdgeInsets.all(12),
                              child: Row(children: [
                                Expanded(
                                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                                    Text(t.label, style: const TextStyle(fontWeight: FontWeight.w700)),
                                    const SizedBox(height: 2),
                                    Text(t.note, style: _small),
                                  ]),
                                ),
                                const SizedBox(width: 8),
                                Text('${t.kcal}', style: lyfeDisplay(20).copyWith(color: LyfeColors.lime)),
                              ]),
                            ),
                          ),
                        ),
                      ),
                    const SizedBox(height: 4),
                    Text(
                      p.calorieTarget != null
                          ? 'Using your chosen target: $_currentTarget kcal.'
                          : 'Using the app’s formula target: $_currentTarget kcal. Tap one above to use it instead.',
                      style: const TextStyle(fontSize: 12, color: LyfeColors.soft),
                    ),
                    if (p.calorieTarget != null)
                      TextButton(
                        onPressed: _saving ? null : () => _setTarget(null),
                        child: const Text('go back to the formula target'),
                      ),
                  ]),
                ),
                const SizedBox(height: 12),
                const Text(
                  'This is general guidance, not medical advice. If you are pregnant, breastfeeding, '
                  'under 18, have diabetes, an eating disorder history or another condition, '
                  'please set targets with a doctor or dietitian.',
                  style: TextStyle(fontSize: 11, color: LyfeColors.muted, height: 1.4),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }

  Widget _need(String label, int have, int need) => Padding(
        padding: const EdgeInsets.only(bottom: 4),
        child: Row(children: [
          Icon(have >= need ? Icons.check_circle_rounded : Icons.radio_button_unchecked,
              size: 16, color: have >= need ? LyfeColors.lime : LyfeColors.muted),
          const SizedBox(width: 8),
          Expanded(child: Text(label, style: const TextStyle(fontSize: 13))),
          Text('${have > need ? need : have} / $need', style: const TextStyle(fontSize: 12, color: LyfeColors.soft)),
        ]),
      );

  Future<void> _confirm(String label, int kcal) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        backgroundColor: LyfeColors.surface,
        title: Text('Use $kcal kcal a day?'),
        content: Text('“$label”. Your Today ring, macros and limits will use this. You can change it any time.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('cancel')),
          TextButton(onPressed: () => Navigator.pop(c, true), child: const Text('use it')),
        ],
      ),
    );
    if (ok == true) _setTarget(kcal);
  }
}
