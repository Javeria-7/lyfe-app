import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../app/theme.dart';
import '../../widgets/step_progress.dart';
import '../onboarding/nutrition_plan.dart';
import '../onboarding/onboarding_data.dart';
import 'focus.dart';
import 'nutrients.dart';

/// Today's vitamins, minerals and limits, with "how to boost" for each one.
class NutrientsScreen extends StatefulWidget {
  const NutrientsScreen({super.key});

  @override
  State<NutrientsScreen> createState() => _NutrientsScreenState();
}

class _NutrientsScreenState extends State<NutrientsScreen> {
  SupabaseClient get _db => Supabase.instance.client;
  Map<String, double>? _totals;
  Map<String, double>? _targets;
  List<Map<String, dynamic>> _logs = [];
  ({double protein, double proteinTarget})? _protein;
  String? _error;
  final Set<String> _focus = {}; // skin, hair, energy, muscle, bones
  int _waterMl = 0;
  int _waterTarget = 2200;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final now = DateTime.now();
      final start = DateTime(now.year, now.month, now.day);
      final r = await Future.wait<Object?>([
        _db.from('profiles').select().eq('id', _db.auth.currentUser!.id).single(),
        _db
            .from('food_logs')
            .select('name, tag, protein_g, ${nutrientKeys.join(', ')}')
            .gte('eaten_at', start.toUtc().toIso8601String())
            .lt('eaten_at', start.add(const Duration(days: 1)).toUtc().toIso8601String()),
        _db.from('water_logs').select('ml').gte('logged_at', start.toUtc().toIso8601String()),
      ]);
      final water = (r[2] as List).fold<int>(0, (sum, w) => sum + ((w['ml'] as num?)?.toInt() ?? 0));
      final row = r[0] as Map<String, dynamic>;
      final focus = ((row['focus_areas'] as List?) ?? const []).cast<String>();
      final profile = OnboardingData.fromProfileRow(r[0] as Map<String, dynamic>);
      final NutritionPlan plan = computePlan(profile);
      final logs = (r[1] as List).cast<Map<String, dynamic>>();
      if (!mounted) return;
      setState(() {
        _logs = logs;
        _totals = sumLogs(logs);
        _targets = dailyTargets(sex: profile.sex, age: profile.age ?? 25, plan: plan);
        _protein = (
          protein: logs.fold(0.0, (s, l) => s + ((l['protein_g'] as num?)?.toDouble() ?? 0)),
          proteinTarget: plan.proteinG.toDouble(),
        );
        _error = null;
        _waterMl = water;
        _waterTarget = waterTargetMl(profile.sex);
        _focus
          ..clear()
          ..addAll(focus.where((k) => focuses.any((f) => f.key == k)));
      });
    } catch (_) {
      if (mounted) setState(() => _error = "Couldn't load today. Pull down to retry.");
    }
  }

  Future<void> _toggleFocus(String key) async {
    setState(() {
      if (!_focus.remove(key)) _focus.add(key);
    });
    try {
      await _db.from('profiles').update({'focus_areas': _focus.toList()}).eq('id', _db.auth.currentUser!.id);
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
            content: Text("Couldn't save your focus. Run the latest database step, then try again.")));
      }
    }
  }

  Widget _focusCard(FocusArea f) {
    final p = _protein!;
    Widget line(String text, double have, double need, String unit) {
      final ok = have >= need;
      return Padding(
        padding: const EdgeInsets.only(bottom: 4),
        child: Row(children: [
          Icon(ok ? Icons.check_circle_rounded : Icons.radio_button_unchecked,
              size: 16, color: ok ? LyfeColors.lime : LyfeColors.muted),
          const SizedBox(width: 8),
          Expanded(child: Text(text, style: const TextStyle(fontSize: 13))),
          Text('${_fmt(have)} / ${_fmt(need)} $unit', style: const TextStyle(fontSize: 12, color: LyfeColors.soft)),
        ]),
      );
    }

    return Container(
      margin: const EdgeInsets.only(top: 10),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: LyfeColors.field,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: LyfeColors.violet.withValues(alpha: 0.35)),
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text('${f.emoji} ${f.label}', style: lyfeDisplay(17)),
        const SizedBox(height: 8),
        for (final k in f.nutrients)
          line('${nutrientByKey(k).emoji} ${nutrientByKey(k).label}', _totals![k]!, _targets![k]!, nutrientByKey(k).unit),
        if (f.protein) line('💪 protein', p.protein, p.proteinTarget, 'g'),
        line('💧 water', _waterMl.toDouble(), _waterTarget.toDouble(), 'ml'),
        const SizedBox(height: 8),
        for (final h in f.habits)
          Padding(
            padding: const EdgeInsets.only(bottom: 4),
            child: Text('• $h', style: const TextStyle(fontSize: 12, height: 1.4, color: LyfeColors.soft)),
          ),
        const SizedBox(height: 6),
        Text('🩺 ${f.check}', style: const TextStyle(fontSize: 12, height: 1.4, color: LyfeColors.lavender)),
      ]),
    );
  }

  void _openBoost(Nutrient n) => showModalBottomSheet<void>(
        context: context,
        isScrollControlled: true,
        backgroundColor: LyfeColors.surface,
        shape: const RoundedRectangleBorder(
            borderRadius: BorderRadius.vertical(top: Radius.circular(28))),
        builder: (_) => _BoostSheet(
          nutrient: n,
          target: _targets![n.key]!,
          amount: _totals![n.key]!,
          todayLogs: _logs,
        ),
      );

  String _fmt(double v) => v >= 100 ? v.round().toString() : v.toStringAsFixed(v >= 10 ? 0 : 1);

  Widget _row(Nutrient n) {
    final amount = _totals![n.key]!;
    final target = _targets![n.key]!;
    final s = statusFor(n, amount, target);
    final Color color = n.isLimit
        ? (s.progress > 1 ? LyfeColors.peach : s.progress > 0.8 ? const Color(0xFFFFD58A) : LyfeColors.mint)
        : (s.progress >= 1 ? LyfeColors.mint : s.progress >= 0.5 ? LyfeColors.lavender : LyfeColors.cyan);
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Material(
        color: LyfeColors.field,
        borderRadius: BorderRadius.circular(18),
        child: InkWell(
          borderRadius: BorderRadius.circular(18),
          onTap: () => _openBoost(n),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(14, 12, 10, 12),
            child: Row(
              children: [
                Text(n.emoji, style: const TextStyle(fontSize: 22)),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Text(n.label, style: const TextStyle(fontWeight: FontWeight.w700)),
                          const Spacer(),
                          Text('${_fmt(amount)} / ${_fmt(target)} ${n.unit}',
                              style: const TextStyle(fontSize: 12, color: LyfeColors.soft)),
                        ],
                      ),
                      const SizedBox(height: 6),
                      ClipRRect(
                        borderRadius: BorderRadius.circular(4),
                        child: LinearProgressIndicator(
                          value: s.progress.clamp(0.0, 1.0),
                          minHeight: 7,
                          backgroundColor: LyfeColors.surfaceHigh,
                          valueColor: AlwaysStoppedAnimation(color),
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(s.status, style: TextStyle(fontSize: 11, color: color)),
                    ],
                  ),
                ),
                const SizedBox(width: 4),
                const Icon(Icons.chevron_right_rounded, color: LyfeColors.muted),
              ],
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final totals = _totals;
    final lows = totals == null
        ? <Nutrient>[]
        : [
            for (final n in nutrients)
              if (!n.isLimit && statusFor(n, totals[n.key]!, _targets![n.key]!).progress < 0.5) n
          ];
    return Scaffold(
      body: SafeArea(
        child: RefreshIndicator(
          onRefresh: _load,
          child: ListView(
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 32),
            children: [
              Row(
                children: [
                  LyfeBackButton(onPressed: () => context.go('/today')),
                  const SizedBox(width: 12),
                  Text('nutrients', style: lyfeDisplay(26)),
                ],
              ),
              const SizedBox(height: 8),
              const Text('Tap any one to see what helps. Numbers are estimates from what you logged.',
                  style: TextStyle(fontSize: 13, color: LyfeColors.muted)),
              if (_error != null)
                Padding(
                  padding: const EdgeInsets.only(top: 40),
                  child: Text(_error!, style: const TextStyle(color: LyfeColors.peach)),
                ),
              if (totals == null && _error == null)
                const Padding(
                  padding: EdgeInsets.only(top: 80),
                  child: Center(child: CircularProgressIndicator()),
                ),
              if (totals != null) ...[
                if (_logs.isEmpty)
                  const _Hint('Log a meal and your vitamins and minerals will start filling up here.')
                else if (lows.isNotEmpty && DateTime.now().hour >= 14)
                  _Hint('Low so far: ${lows.take(3).map((n) => n.label).join(', ')}. '
                      'Tap one to see easy foods that boost it.'),
                const SizedBox(height: 14),
                Text('my focus', style: lyfeDisplay(18)),
                const SizedBox(height: 4),
                const Text('Pick what you want to feel or look better in. Lyfe shows what matters most for it.',
                    style: TextStyle(fontSize: 12, color: LyfeColors.muted)),
                const SizedBox(height: 8),
                Wrap(spacing: 8, runSpacing: 8, children: [
                  for (final f in focuses)
                    ChoiceChip(
                      label: Text('${f.emoji} ${f.label}'),
                      selected: _focus.contains(f.key),
                      showCheckmark: false,
                      selectedColor: LyfeColors.violet,
                      backgroundColor: LyfeColors.field,
                      side: BorderSide.none,
                      shape: const StadiumBorder(),
                      labelStyle: TextStyle(
                          fontSize: 13, color: _focus.contains(f.key) ? LyfeColors.bgDeep : LyfeColors.soft),
                      onSelected: (_) => _toggleFocus(f.key),
                    ),
                ]),
                for (final f in focuses.where((f) => _focus.contains(f.key))) _focusCard(f),
                const SizedBox(height: 16),
                Text('keep under', style: lyfeDisplay(18)),
                const SizedBox(height: 8),
                for (final n in nutrients.where((n) => n.isLimit)) _row(n),
                const SizedBox(height: 10),
                Text('try to reach', style: lyfeDisplay(18)),
                const SizedBox(height: 8),
                if (_protein != null)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: Text(
                      '💪 protein: ${_protein!.protein.round()} / ${_protein!.proteinTarget.round()} g (on Today)',
                      style: const TextStyle(fontSize: 13, color: LyfeColors.soft),
                    ),
                  ),
                for (final n in [
                  ...focusNutrients(_focus).map(nutrientByKey),
                  ...nutrients.where((n) => !n.isLimit && !focusNutrients(_focus).contains(n.key)),
                ])
                  _row(n),
                const SizedBox(height: 12),
                const Text(
                  'Targets: NIH daily values for your age and sex. Limits: WHO. '
                  'Foods without full data (some of "my foods", quick notes) count only what we know. '
                  'This is guidance, not medical advice.',
                  style: TextStyle(fontSize: 11, color: LyfeColors.muted, height: 1.4),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _Hint extends StatelessWidget {
  const _Hint(this.text);
  final String text;

  @override
  Widget build(BuildContext context) => Container(
        margin: const EdgeInsets.only(top: 12),
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: LyfeColors.border),
        ),
        child: Row(
          children: [
            const Icon(Icons.auto_awesome_rounded, color: LyfeColors.lime, size: 18),
            const SizedBox(width: 10),
            Expanded(child: Text(text, style: const TextStyle(fontSize: 13, height: 1.4))),
          ],
        ),
      );
}

/// What boosts this nutrient (or where it came from today, for limits).
class _BoostSheet extends StatefulWidget {
  const _BoostSheet({
    required this.nutrient,
    required this.target,
    required this.amount,
    required this.todayLogs,
  });

  final Nutrient nutrient;
  final double target;
  final double amount;
  final List<Map<String, dynamic>> todayLogs;

  @override
  State<_BoostSheet> createState() => _BoostSheetState();
}

class _BoostSheetState extends State<_BoostSheet> {
  List<Map<String, dynamic>>? _best;

  @override
  void initState() {
    super.initState();
    if (!widget.nutrient.isLimit) _loadBest();
  }

  /// Foods from the list with the most of this nutrient in one serving.
  Future<void> _loadBest() async {
    final k = widget.nutrient.key;
    try {
      final rows = List<Map<String, dynamic>>.from(await Supabase.instance.client
          .from('foods')
          .select('name, serving_name, serving_g, tag, $k')
          .gt(k, 0)
          .limit(200));
      double perServing(Map<String, dynamic> r) =>
          ((r[k] as num).toDouble()) * ((r['serving_g'] as num).toDouble()) / 100;
      rows.sort((a, b) => perServing(b).compareTo(perServing(a)));
      // Prefer everyday foods over treats when they're close.
      var picks = rows.where((r) => r['tag'] != 'treat').take(6).toList();
      if (picks.isEmpty) picks = rows.take(6).toList();
      if (mounted) {
        setState(() => _best = [
              for (final r in picks) {...r, 'per_serving': perServing(r)}
            ]);
      }
    } catch (_) {
      if (mounted) setState(() => _best = []);
    }
  }

  String _fmt(double v) => v >= 100 ? v.round().toString() : v.toStringAsFixed(v >= 10 ? 0 : 1);

  @override
  Widget build(BuildContext context) {
    final n = widget.nutrient;
    final sources = [...widget.todayLogs.where((l) => ((l[n.key] as num?) ?? 0) > 0)]
      ..sort((a, b) => ((b[n.key] as num).toDouble()).compareTo((a[n.key] as num).toDouble()));
    final left = widget.target - widget.amount;

    return SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(22, 22, 22, 18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('${n.emoji}  ${n.label}', style: lyfeDisplay(22)),
            const SizedBox(height: 6),
            Text(
              n.isLimit
                  ? (left >= 0
                      ? '${_fmt(left)} ${n.unit} left before your daily limit.'
                      : '${_fmt(-left)} ${n.unit} over your limit today. Tomorrow is a fresh start.')
                  : (left > 0
                      ? '${_fmt(left)} ${n.unit} more to reach today’s target.'
                      : 'You reached today’s target 🎉'),
              style: const TextStyle(color: LyfeColors.soft),
            ),
            const SizedBox(height: 14),
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: LyfeColors.field,
                borderRadius: BorderRadius.circular(16),
              ),
              child: Text(n.tip, style: const TextStyle(fontSize: 13, height: 1.45)),
            ),
            if (!n.isLimit) ...[
              const SizedBox(height: 16),
              Text('best in your food list', style: lyfeDisplay(16)),
              const SizedBox(height: 8),
              if (_best == null)
                const Center(child: CircularProgressIndicator())
              else if (_best!.isEmpty)
                const Text('No data yet.', style: TextStyle(color: LyfeColors.muted))
              else
                for (final r in _best!)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 6),
                    child: Row(
                      children: [
                        Expanded(child: Text('${r['name']} · ${r['serving_name']}')),
                        Text(
                          '${_fmt(r['per_serving'] as double)} ${n.unit}'
                          ' (${((r['per_serving'] as double) / widget.target * 100).round()}%)',
                          style: const TextStyle(color: LyfeColors.lime, fontSize: 13),
                        ),
                      ],
                    ),
                  ),
            ],
            if (sources.isNotEmpty) ...[
              const SizedBox(height: 16),
              Text('today it came from', style: lyfeDisplay(16)),
              const SizedBox(height: 8),
              for (final l in sources.take(4))
                Padding(
                  padding: const EdgeInsets.only(bottom: 6),
                  child: Row(
                    children: [
                      Expanded(child: Text('${l['name'] ?? 'food'}')),
                      Text('${_fmt((l[n.key] as num).toDouble())} ${n.unit}',
                          style: const TextStyle(color: LyfeColors.soft, fontSize: 13)),
                    ],
                  ),
                ),
            ],
          ],
        ),
      ),
    );
  }
}
