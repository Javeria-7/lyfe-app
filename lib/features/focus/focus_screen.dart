import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../app/theme.dart';
import '../../widgets/step_progress.dart';
import 'focus.dart';
import 'focus_repository.dart';

/// "My focus": pick what you want (skin, hair, colour, muscle, lean, bloating, energy)
/// and follow a daily checklist built from your own logs.
class FocusScreen extends StatefulWidget {
  const FocusScreen({super.key});

  @override
  State<FocusScreen> createState() => _FocusScreenState();
}

class _FocusScreenState extends State<FocusScreen> {
  final _repo = FocusRepository();
  FocusData? _data;
  Set<String> _focus = {};
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final d = await _repo.load();
      if (mounted) {
        setState(() {
          _data = d;
          _focus = {...d.focus};
          _error = null;
        });
      }
    } catch (_) {
      if (mounted) setState(() => _error = "Couldn't load. Pull down to retry.");
    }
  }

  Future<void> _toggle(String key) async {
    final next = {..._focus};
    next.contains(key) ? next.remove(key) : next.add(key);
    setState(() => _focus = next);
    try {
      await _repo.saveFocus(next);
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
            content: Text("Couldn't save. Run the latest database step, then try again.")));
      }
    }
  }

  static const _small = TextStyle(fontSize: 12, color: LyfeColors.muted, height: 1.45);

  @override
  Widget build(BuildContext context) {
    final d = _data;
    final checks = d == null ? <CheckResult>[] : todayChecks(_focus, d.inputs);
    final done = checks.where((c) => c.done).length;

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
                Expanded(child: Text('my focus', style: lyfeDisplay(26))),
              ]),
              const SizedBox(height: 6),
              const Text('Pick what you want to work on. Lyfe builds a daily checklist from what you log.',
                  style: _small),
              const SizedBox(height: 14),
              if (_error != null) Text(_error!, style: const TextStyle(color: LyfeColors.peach)),
              if (d == null && _error == null)
                const Padding(padding: EdgeInsets.only(top: 60), child: Center(child: CircularProgressIndicator())),
              if (d != null) ...[
                Wrap(spacing: 8, runSpacing: 8, children: [
                  for (final f in focusAreas)
                    FilterChip(
                      label: Text('${f.emoji} ${f.label}'),
                      selected: _focus.contains(f.key),
                      showCheckmark: false,
                      selectedColor: LyfeColors.lime,
                      backgroundColor: LyfeColors.field,
                      side: BorderSide.none,
                      shape: const StadiumBorder(),
                      labelStyle: TextStyle(
                        fontSize: 13,
                        color: _focus.contains(f.key) ? LyfeColors.bgDeep : LyfeColors.soft,
                        fontWeight: _focus.contains(f.key) ? FontWeight.w700 : FontWeight.w500,
                      ),
                      onSelected: (_) => _toggle(f.key),
                    ),
                ]),
                const SizedBox(height: 16),
                if (_focus.isEmpty)
                  const Text('Tap one or more above to start.', style: _small)
                else ...[
                  // ---- today's checklist ----
                  Container(
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(color: LyfeColors.surface, borderRadius: BorderRadius.circular(24)),
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Row(children: [
                        Text('today', style: lyfeDisplay(20)),
                        const Spacer(),
                        Text('$done / ${checks.length} ✓',
                            style: const TextStyle(color: LyfeColors.lime, fontWeight: FontWeight.w700)),
                      ]),
                      const SizedBox(height: 8),
                      ClipRRect(
                        borderRadius: BorderRadius.circular(5),
                        child: LinearProgressIndicator(
                          value: checks.isEmpty ? 0 : done / checks.length,
                          minHeight: 8,
                          backgroundColor: LyfeColors.field,
                          valueColor: const AlwaysStoppedAnimation(LyfeColors.lime),
                        ),
                      ),
                      const SizedBox(height: 10),
                      for (final c in checks)
                        Padding(
                          padding: const EdgeInsets.symmetric(vertical: 4),
                          child: Row(children: [
                            Icon(c.done ? Icons.check_circle_rounded : Icons.radio_button_unchecked,
                                size: 20, color: c.done ? LyfeColors.lime : LyfeColors.muted),
                            const SizedBox(width: 10),
                            Expanded(child: Text(c.label, style: const TextStyle(fontSize: 14))),
                            Text(c.detail, style: const TextStyle(fontSize: 12, color: LyfeColors.soft)),
                          ]),
                        ),
                      const SizedBox(height: 6),
                      const Text('Log food, water, steps, sleep and workouts and these tick themselves.', style: _small),
                    ]),
                  ),
                  const SizedBox(height: 14),
                  // ---- bloating patterns ----
                  if (_focus.contains('bloating')) _bloatingCard(d),
                  // ---- guidance per focus ----
                  for (final f in focusAreas.where((f) => _focus.contains(f.key)))
                    Container(
                      margin: const EdgeInsets.only(bottom: 12),
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(color: LyfeColors.surface, borderRadius: BorderRadius.circular(24)),
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Text('${f.emoji} ${f.label}', style: lyfeDisplay(18)),
                        const SizedBox(height: 8),
                        Text(f.helps, style: const TextStyle(fontSize: 13, height: 1.45)),
                        const SizedBox(height: 8),
                        Text('🍽️ foods that help: ${f.foods}',
                            style: const TextStyle(fontSize: 13, color: LyfeColors.lavender, height: 1.45)),
                        const SizedBox(height: 8),
                        Text('🩺 ${f.doctor}', style: const TextStyle(fontSize: 12, color: LyfeColors.peach, height: 1.45)),
                      ]),
                    ),
                  const Text(
                    'Food and habits support skin, hair and energy, but they are not a cure. '
                    'Results take weeks. This is general guidance, not medical advice.',
                    style: TextStyle(fontSize: 11, color: LyfeColors.muted, height: 1.45),
                  ),
                ],
              ],
            ],
          ),
        ),
      ),
    );
  }

  Widget _bloatingCard(FocusData d) => Container(
        margin: const EdgeInsets.only(bottom: 12),
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: LyfeColors.surface,
          borderRadius: BorderRadius.circular(24),
          border: Border.all(color: LyfeColors.cyan.withValues(alpha: 0.4)),
        ),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text('🎈 your bloating pattern', style: lyfeDisplay(18)),
          const SizedBox(height: 8),
          if (d.suspects.isEmpty)
            Text(
              d.bloatedDays < 3
                  ? 'Log bloating in Rhythm → daily check-in. After 3 bloated days, Lyfe looks for foods '
                      'that show up more on those days. (${d.bloatedDays}/3 so far this month)'
                  : 'No clear food pattern yet. Salt, eating fast, fizzy drinks, stress or your cycle may matter more.',
              style: _small,
            )
          else ...[
            const Text('Foods that showed up more on your bloated days:', style: TextStyle(fontSize: 13)),
            const SizedBox(height: 6),
            for (final s in d.suspects)
              Text('• ${s.food} (on ${s.bloatedDays} bloated days)',
                  style: const TextStyle(fontSize: 13, color: LyfeColors.cyan)),
            const SizedBox(height: 6),
            const Text(
              'This is a hint, not proof. Try a smaller amount or skip one of these for a week and see if it helps.',
              style: _small,
            ),
          ],
        ]),
      );
}
