import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../app/theme.dart';
import '../../widgets/gradient_button.dart';
import '../../widgets/step_progress.dart';
import '../onboarding/nutrition_plan.dart';
import '../onboarding/onboarding_data.dart';

/// "My goals & macros": pick several goals and a macro style, see the
/// research-based ranges and what fits you best, preview, then save.
class GoalsScreen extends StatefulWidget {
  const GoalsScreen({super.key});

  @override
  State<GoalsScreen> createState() => _GoalsScreenState();
}

class _GoalsScreenState extends State<GoalsScreen> {
  SupabaseClient get _db => Supabase.instance.client;
  OnboardingData? _d;
  String? _error;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final row = await _db.from('profiles').select().eq('id', _db.auth.currentUser!.id).single();
      final d = OnboardingData.fromProfileRow(row);
      if (d.goals.isEmpty) d.goals.add(d.goalDetail);
      if (mounted) setState(() => _d = d);
    } catch (_) {
      if (mounted) setState(() => _error = "Couldn't load your profile. Pull down to retry.");
    }
  }

  void _toggleGoal(String v) {
    final d = _d!;
    setState(() {
      if (d.goals.contains(v)) {
        if (d.goals.length > 1) d.goals.remove(v);
      } else {
        if (v == 'stay') d.goals.clear();
        d.goals
          ..remove('stay')
          ..add(v);
      }
    });
  }

  Future<void> _save() async {
    final d = _d!;
    final mode = resolveMode(d.goals);
    setState(() => _saving = true);
    try {
      await _db.from('profiles').update({
        'goals': d.goals.toList(),
        'goal_detail': d.goals.first,
        'goal': switch (mode) { 'cut' => 'lose', 'lean_bulk' || 'gain' => 'gain', _ => 'maintain' },
        'macro_style': d.macroStyle,
      }).eq('id', _db.auth.currentUser!.id);
      if (!mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(const SnackBar(content: Text('Saved ✓ Today now uses your new targets.')));
      context.go('/today');
    } catch (_) {
      if (mounted) {
        setState(() => _saving = false);
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
            content: Text("Couldn't save. Run the latest database step, then try again.")));
      }
    }
  }

  static const _small = TextStyle(fontSize: 12, color: LyfeColors.muted, height: 1.45);

  Widget _box(Widget child) => Container(
        width: double.infinity,
        padding: const EdgeInsets.all(16),
        margin: const EdgeInsets.only(bottom: 12),
        decoration: BoxDecoration(color: LyfeColors.surface, borderRadius: BorderRadius.circular(24)),
        child: child,
      );

  Widget _chip(String label, bool on, VoidCallback tap, {Color color = LyfeColors.violet}) => ChoiceChip(
        label: Text(label),
        selected: on,
        showCheckmark: false,
        selectedColor: color,
        backgroundColor: LyfeColors.field,
        side: BorderSide.none,
        shape: const StadiumBorder(),
        labelStyle: TextStyle(
            fontSize: 13, fontWeight: on ? FontWeight.w700 : FontWeight.w500,
            color: on ? LyfeColors.bgDeep : LyfeColors.soft),
        onSelected: (_) => tap(),
      );

  /// A bar showing your value inside the recommended range.
  Widget _rangeRow(String label, String value, double you, double low, double high, double max, Color color) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Text(label, style: const TextStyle(fontWeight: FontWeight.w700)),
          const Spacer(),
          Text(value, style: TextStyle(color: color, fontWeight: FontWeight.w700, fontSize: 13)),
        ]),
        const SizedBox(height: 6),
        LayoutBuilder(builder: (context, c) {
          final w = c.maxWidth;
          double x(double v) => (v / max).clamp(0.0, 1.0) * w;
          return SizedBox(
            height: 14,
            child: Stack(children: [
              Container(height: 8, margin: const EdgeInsets.only(top: 3), decoration: BoxDecoration(
                  color: LyfeColors.field, borderRadius: BorderRadius.circular(4))),
              Positioned(
                left: x(low),
                width: x(high) - x(low),
                top: 3,
                height: 8,
                child: Container(decoration: BoxDecoration(
                    color: color.withValues(alpha: 0.35), borderRadius: BorderRadius.circular(4))),
              ),
              Positioned(
                left: (x(you) - 3).clamp(0.0, w - 6),
                top: 0,
                width: 6,
                height: 14,
                child: Container(decoration: BoxDecoration(
                    color: color, borderRadius: BorderRadius.circular(3))),
              ),
            ]),
          );
        }),
        const SizedBox(height: 2),
        Text('recommended: ${_fmt(low)}–${_fmt(high)}', style: const TextStyle(fontSize: 11, color: LyfeColors.muted)),
      ]),
    );
  }

  String _fmt(double v) => v == v.roundToDouble() ? v.round().toString() : v.toStringAsFixed(1);

  @override
  Widget build(BuildContext context) {
    final d = _d;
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
                Expanded(child: Text('my goals & macros', style: lyfeDisplay(24))),
              ]),
              const SizedBox(height: 14),
              if (_error != null) Text(_error!, style: const TextStyle(color: LyfeColors.peach)),
              if (d == null && _error == null)
                const Padding(padding: EdgeInsets.only(top: 60), child: Center(child: CircularProgressIndicator())),
              if (d != null) ..._content(d),
            ],
          ),
        ),
      ),
    );
  }

  List<Widget> _content(OnboardingData d) {
    final plan = computePlan(d);
    final mode = goalModes[plan.mode]!;
    final rec = recommendStyle(d, plan.mode);
    final w = d.weightKg!;
    final protMin = plan.mode == 'maintain' ? 0.8 : 1.6;
    final protMax = plan.mode == 'maintain' ? 1.6 : 2.2;
    final carbsGkg = plan.carbsG / w;
    final activityCarbs = switch (d.activity) {
      'very_active' => (6.0, 10.0),
      'moderate' => (5.0, 7.0),
      _ => (3.0, 5.0),
    };

    return [
      // ---- 1. goals ----
      _box(Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        const Text('1 · what do you want? (pick one or more)', style: TextStyle(fontSize: 12, color: LyfeColors.lime)),
        const SizedBox(height: 10),
        Wrap(spacing: 8, runSpacing: 8, children: [
          for (final (v, label) in goalChoices)
            _chip(label, d.goals.contains(v), () => _toggleGoal(v), color: LyfeColors.lime),
        ]),
        const SizedBox(height: 14),
        Text('→ your plan: ${mode.label}', style: lyfeDisplay(18)),
        const SizedBox(height: 4),
        Text('expected: ${mode.rate}', style: const TextStyle(fontSize: 13, color: LyfeColors.soft)),
        const SizedBox(height: 6),
        Text(mode.why, style: _small),
        if (plan.mode == 'recomp' || plan.mode == 'lean_bulk' || plan.mode == 'cut') ...[
          const SizedBox(height: 6),
          const Text('💪 Strength training 2–4× a week (gym or home) is what tells your body to keep or build muscle.',
              style: TextStyle(fontSize: 12, color: LyfeColors.lavender, height: 1.45)),
        ],
        if (d.calorieTarget != null) ...[
          const SizedBox(height: 6),
          Text('Calories use your own target (${d.calorieTarget} kcal) from “my maintenance”.', style: _small),
        ],
      ])),

      // ---- 2. style ----
      _box(Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        const Text('2 · how to split your calories', style: TextStyle(fontSize: 12, color: LyfeColors.pink)),
        const SizedBox(height: 10),
        Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: LyfeColors.lime.withValues(alpha: 0.08),
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: LyfeColors.lime.withValues(alpha: 0.4)),
          ),
          child: Text('✨ best for you: ${macroStyles[rec.style]!.label}\n${rec.reason}',
              style: const TextStyle(fontSize: 12, height: 1.45)),
        ),
        const SizedBox(height: 10),
        Wrap(spacing: 8, runSpacing: 8, children: [
          _chip('auto (recommended)', d.macroStyle == 'auto', () => setState(() => d.macroStyle = 'auto')),
          for (final s in macroStyles.values)
            _chip(s.label, d.macroStyle == s.key, () => setState(() => d.macroStyle = s.key)),
        ]),
        const SizedBox(height: 8),
        Text(macroStyles[plan.style]!.summary, style: _small),
      ])),

      // ---- 3. result vs research ranges ----
      _box(Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        const Text('3 · your daily targets', style: TextStyle(fontSize: 12, color: LyfeColors.cyan)),
        const SizedBox(height: 6),
        Text('${plan.calories} kcal', style: lyfeDisplay(30)),
        Text('${plan.proteinG} g protein · ${plan.carbsG} g carbs · ${plan.fatG} g fat',
            style: const TextStyle(color: LyfeColors.soft)),
        const SizedBox(height: 14),
        _rangeRow('protein (g per kg)', '${plan.proteinPerKg.toStringAsFixed(1)} g/kg · ${plan.proteinPct}%',
            plan.proteinPerKg, protMin, protMax, 3.0, LyfeColors.lavender),
        _rangeRow('carbs (% of calories)', '${plan.carbsPct}% · ${carbsGkg.toStringAsFixed(1)} g/kg',
            plan.carbsPct.toDouble(), 45, 65, 80, const Color(0xFFFFC7A8)),
        _rangeRow('carbs for your training (g per kg)', '${carbsGkg.toStringAsFixed(1)} g/kg',
            carbsGkg, activityCarbs.$1, activityCarbs.$2, 12, const Color(0xFFFFC7A8)),
        _rangeRow('fat (% of calories)', '${plan.fatPct}%', plan.fatPct.toDouble(), 20, 35, 50, LyfeColors.mint),
        _rangeRow('fibre (g)', '${plan.fiberG} g', plan.fiberG.toDouble(), 25, 38, 50, LyfeColors.lime),
        Text('limits: sugar under ${plan.sugarLimitG} g · sodium under ${plan.sodiumLimitMg} mg · '
            'saturated fat under ${plan.satFatLimitG} g', style: _small),
        if (plan.style == 'lower_carb')
          const Padding(
            padding: EdgeInsets.only(top: 6),
            child: Text('Lower carb goes a little under 45%, which is fine for many people, '
                'but carbs never go below 130 g (the daily minimum for your brain).', style: _small),
          ),
      ])),

      GradientButton(label: _saving ? 'saving…' : 'save my plan', loading: _saving, onPressed: _save),
      const SizedBox(height: 16),

      // ---- sources ----
      _box(Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        const Text('where these numbers come from', style: TextStyle(fontWeight: FontWeight.w700)),
        const SizedBox(height: 8),
        for (final (claim, source) in evidence)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Text.rich(TextSpan(children: [
              TextSpan(text: '$claim\n', style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600)),
              TextSpan(text: source, style: _small),
            ])),
          ),
        const Text(
          'General guidance for healthy adults, not medical advice. Teens, pregnancy, breastfeeding, '
          'kidney disease, diabetes medicines or an eating-disorder history: please plan with a doctor or dietitian.',
          style: TextStyle(fontSize: 11, color: LyfeColors.muted, height: 1.45),
        ),
      ])),
    ];
  }
}
