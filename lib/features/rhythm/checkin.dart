import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../app/theme.dart';

/// One day's steps + how you slept and felt.
class Checkin {
  const Checkin({required this.day, this.steps, this.sleepHours, this.mood, this.energy, this.stress, this.bloating});

  final DateTime day;
  final int? steps;
  final double? sleepHours;
  final String? mood;
  final int? energy;
  final int? stress;
  final int? bloating; // 0 none, 1 a little, 2 a lot, 3 very

  factory Checkin.fromRow(Map<String, dynamic> r) => Checkin(
        day: DateTime.parse(r['day'] as String),
        steps: (r['steps'] as num?)?.toInt(),
        sleepHours: (r['sleep_hours'] as num?)?.toDouble(),
        mood: r['mood'] as String?,
        energy: (r['energy'] as num?)?.toInt(),
        stress: (r['stress'] as num?)?.toInt(),
        bloating: (r['bloating'] as num?)?.toInt(),
      );
}

class CheckinData {
  const CheckinData({required this.today, required this.week, required this.stepsGoal});
  final Checkin today;
  final List<Checkin> week; // last 7 days, oldest first (missing days = empty)
  final int stepsGoal;

  double? get avgSleep {
    final s = [for (final c in week) if (c.sleepHours != null) c.sleepHours!];
    return s.isEmpty ? null : s.reduce((a, b) => a + b) / s.length;
  }
}

String dayKey(DateTime d) =>
    '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

class CheckinRepository {
  SupabaseClient get _db => Supabase.instance.client;

  Future<CheckinData> load() async {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final from = today.subtract(const Duration(days: 6));
    final r = await Future.wait<Object?>([
      _db.from('daily_checkins').select().gte('day', dayKey(from)).lte('day', dayKey(today)),
      _db.from('profiles').select('steps_goal').eq('id', _db.auth.currentUser!.id).single(),
    ]);
    final byDay = {
      for (final row in (r[0] as List).cast<Map<String, dynamic>>()) row['day'] as String: Checkin.fromRow(row)
    };
    final week = [
      for (var i = 0; i < 7; i++)
        byDay[dayKey(from.add(Duration(days: i)))] ?? Checkin(day: from.add(Duration(days: i)))
    ];
    return CheckinData(
      today: week.last,
      week: week,
      stepsGoal: ((r[1] as Map)['steps_goal'] as num?)?.toInt() ?? 7000,
    );
  }

  /// Saves only the fields given, for today (other fields stay as they were).
  Future<void> save(Map<String, Object?> fields) {
    final now = DateTime.now();
    return _db.from('daily_checkins').upsert({
      'user_id': _db.auth.currentUser!.id,
      'day': dayKey(now),
      ...fields,
      'updated_at': now.toUtc().toIso8601String(),
    }, onConflict: 'user_id,day');
  }

  Future<void> setStepsGoal(int goal) =>
      _db.from('profiles').update({'steps_goal': goal}).eq('id', _db.auth.currentUser!.id);
}

// ---------------- Steps ----------------

class StepsCard extends StatelessWidget {
  const StepsCard({super.key, required this.data, required this.onChanged});

  final CheckinData data;
  final VoidCallback onChanged;

  Future<void> _open(BuildContext context) async {
    final saved = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      backgroundColor: LyfeColors.surface,
      shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(28))),
      builder: (_) => _StepsSheet(current: data.today.steps ?? 0, goal: data.stepsGoal),
    );
    if (saved == true) onChanged();
  }

  @override
  Widget build(BuildContext context) {
    final steps = data.today.steps ?? 0;
    final goal = data.stepsGoal;
    final maxSteps = [goal, ...data.week.map((c) => c.steps ?? 0)].reduce((a, b) => a > b ? a : b);
    const letters = ['M', 'T', 'W', 'T', 'F', 'S', 'S'];
    return Material(
      color: LyfeColors.surface,
      borderRadius: BorderRadius.circular(24),
      child: InkWell(
        borderRadius: BorderRadius.circular(24),
        onTap: () => _open(context),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  const Text('👣 steps', style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700)),
                  const Spacer(),
                  Text('$steps / $goal',
                      style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w700,
                          color: steps >= goal ? LyfeColors.lime : LyfeColors.soft)),
                ],
              ),
              const SizedBox(height: 10),
              SizedBox(
                height: 56,
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    for (final c in data.week)
                      Expanded(
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.end,
                          children: [
                            Container(
                              margin: const EdgeInsets.symmetric(horizontal: 4),
                              height: maxSteps == 0 ? 2 : 2 + 38 * (c.steps ?? 0) / maxSteps,
                              decoration: BoxDecoration(
                                color: (c.steps ?? 0) >= goal ? LyfeColors.lime : LyfeColors.violet,
                                borderRadius: BorderRadius.circular(4),
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text(letters[c.day.weekday - 1],
                                style: const TextStyle(fontSize: 10, color: LyfeColors.muted)),
                          ],
                        ),
                      ),
                  ],
                ),
              ),
              const SizedBox(height: 6),
              Text(
                steps >= goal
                    ? 'Goal reached today 🎉'
                    : 'Tap to add steps from your phone’s health app or watch. A 10-min walk ≈ 1,000 steps.',
                style: const TextStyle(fontSize: 12, color: LyfeColors.muted),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _StepsSheet extends StatefulWidget {
  const _StepsSheet({required this.current, required this.goal});
  final int current;
  final int goal;

  @override
  State<_StepsSheet> createState() => _StepsSheetState();
}

class _StepsSheetState extends State<_StepsSheet> {
  late final _steps = TextEditingController(text: widget.current == 0 ? '' : '${widget.current}');
  late final _goal = TextEditingController(text: '${widget.goal}');
  bool _saving = false;

  @override
  void dispose() {
    _steps.dispose();
    _goal.dispose();
    super.dispose();
  }

  void _add(int n) {
    final v = (int.tryParse(_steps.text) ?? 0) + n;
    setState(() => _steps.text = '$v');
  }

  Future<void> _save() async {
    final steps = int.tryParse(_steps.text.trim()) ?? 0;
    final goal = int.tryParse(_goal.text.trim()) ?? widget.goal;
    if (steps < 0 || steps > 100000 || goal < 1000 || goal > 50000) {
      ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Steps 0–100,000 and a goal of 1,000–50,000, please.')));
      return;
    }
    setState(() => _saving = true);
    try {
      final repo = CheckinRepository();
      await repo.save({'steps': steps});
      if (goal != widget.goal) await repo.setStepsGoal(goal);
      if (mounted) Navigator.pop(context, true);
    } catch (_) {
      if (mounted) {
        setState(() => _saving = false);
        ScaffoldMessenger.of(context)
            .showSnackBar(const SnackBar(content: Text("Couldn't save. Check your internet.")));
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.fromLTRB(20, 20, 20, 20 + MediaQuery.of(context).viewInsets.bottom),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text('steps today', style: lyfeDisplay(22)),
          const SizedBox(height: 4),
          const Text('Copy the number from your phone’s health app or watch, or add a walk.',
              style: TextStyle(fontSize: 12, color: LyfeColors.muted)),
          const SizedBox(height: 14),
          TextField(
            controller: _steps,
            autofocus: true,
            keyboardType: TextInputType.number,
            inputFormatters: [FilteringTextInputFormatter.digitsOnly],
            textAlign: TextAlign.center,
            style: lyfeDisplay(26),
            decoration: const InputDecoration(hintText: '0', suffixText: 'steps'),
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final (label, n) in const [
                ('+ 10-min walk', 1000),
                ('+ 20-min walk', 2000),
                ('+ 500', 500),
                ('+ 5,000', 5000),
              ])
                ActionChip(
                  label: Text(label),
                  backgroundColor: LyfeColors.field,
                  side: BorderSide.none,
                  shape: const StadiumBorder(),
                  onPressed: () => _add(n),
                ),
            ],
          ),
          const SizedBox(height: 14),
          TextField(
            controller: _goal,
            keyboardType: TextInputType.number,
            inputFormatters: [FilteringTextInputFormatter.digitsOnly],
            decoration: const InputDecoration(labelText: 'my daily goal', suffixText: 'steps'),
          ),
          const SizedBox(height: 4),
          const Text('Any steps help. 7,000+ a day is linked with better health; start where you are.',
              style: TextStyle(fontSize: 11, color: LyfeColors.muted)),
          const SizedBox(height: 16),
          FilledButton(
            onPressed: _saving ? null : _save,
            style: FilledButton.styleFrom(
              minimumSize: const Size.fromHeight(52),
              backgroundColor: LyfeColors.ctaStart,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
            ),
            child: Text(_saving ? 'saving…' : 'save steps'),
          ),
        ],
      ),
    );
  }
}

// ---------------- Daily check-in: sleep, mood, energy, stress ----------------

class CheckinCard extends StatefulWidget {
  const CheckinCard({super.key, required this.data, required this.onChanged});

  final CheckinData data;
  final VoidCallback onChanged;

  @override
  State<CheckinCard> createState() => _CheckinCardState();
}

class _CheckinCardState extends State<CheckinCard> {
  static const moods = [('great', '🤩'), ('good', '🙂'), ('okay', '😐'), ('low', '😔'), ('awful', '😣')];
  static const sleeps = [5.0, 6.0, 7.0, 8.0, 9.0];
  final _repo = CheckinRepository();

  Future<void> _save(Map<String, Object?> fields) async {
    try {
      await _repo.save(fields);
      widget.onChanged();
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(const SnackBar(content: Text("Couldn't save. Check your internet.")));
      }
    }
  }

  Future<void> _exactSleep() async {
    final c = TextEditingController(text: widget.data.today.sleepHours?.toString() ?? '');
    final v = await showDialog<double>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: LyfeColors.surface,
        title: const Text('hours of sleep'),
        content: TextField(
          controller: c,
          autofocus: true,
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          decoration: const InputDecoration(hintText: 'e.g. 6.5', suffixText: 'h'),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('cancel')),
          TextButton(onPressed: () => Navigator.pop(ctx, double.tryParse(c.text.trim())), child: const Text('save')),
        ],
      ),
    );
    c.dispose();
    if (v != null && v >= 0 && v <= 24) _save({'sleep_hours': v});
  }

  Widget _scale(String label, int? value, String low, String high, String key) => Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label, style: const TextStyle(fontSize: 12, color: LyfeColors.soft)),
          const SizedBox(height: 6),
          Row(
            children: [
              Text(low, style: const TextStyle(fontSize: 10, color: LyfeColors.muted)),
              const SizedBox(width: 6),
              for (var i = 1; i <= 5; i++)
                Padding(
                  padding: const EdgeInsets.only(right: 6),
                  child: InkWell(
                    customBorder: const CircleBorder(),
                    onTap: () => _save({key: i}),
                    child: Container(
                      width: 30,
                      height: 30,
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: value == i ? LyfeColors.violet : LyfeColors.field,
                      ),
                      child: Text('$i',
                          style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w700,
                              color: value == i ? LyfeColors.bgDeep : LyfeColors.soft)),
                    ),
                  ),
                ),
              Text(high, style: const TextStyle(fontSize: 10, color: LyfeColors.muted)),
            ],
          ),
        ],
      );

  @override
  Widget build(BuildContext context) {
    final t = widget.data.today;
    final avg = widget.data.avgSleep;
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(color: LyfeColors.surface, borderRadius: BorderRadius.circular(24)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text('how are you today?', style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700)),
          const SizedBox(height: 4),
          const Text('10 seconds. Helps you (and the coach) see what affects your energy and cravings.',
              style: TextStyle(fontSize: 12, color: LyfeColors.muted)),
          const SizedBox(height: 12),
          const Text('😴 sleep last night', style: TextStyle(fontSize: 12, color: LyfeColors.soft)),
          const SizedBox(height: 6),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              for (final h in sleeps)
                ChoiceChip(
                  label: Text(h == 5 ? '≤5 h' : h == 9 ? '9+ h' : '${h.round()} h'),
                  selected: t.sleepHours == h,
                  showCheckmark: false,
                  selectedColor: LyfeColors.lavender,
                  backgroundColor: LyfeColors.field,
                  side: BorderSide.none,
                  shape: const StadiumBorder(),
                  visualDensity: VisualDensity.compact,
                  labelStyle: TextStyle(
                      fontSize: 12, color: t.sleepHours == h ? LyfeColors.bgDeep : LyfeColors.soft),
                  onSelected: (_) => _save({'sleep_hours': h}),
                ),
              ActionChip(
                label: Text(t.sleepHours != null && !sleeps.contains(t.sleepHours)
                    ? '${t.sleepHours} h ✎'
                    : 'exact'),
                backgroundColor: LyfeColors.field,
                side: BorderSide.none,
                shape: const StadiumBorder(),
                visualDensity: VisualDensity.compact,
                onPressed: _exactSleep,
              ),
            ],
          ),
          if (avg != null) ...[
            const SizedBox(height: 4),
            Text(
              'this week: ${avg.toStringAsFixed(1)} h a night'
              '${avg < 7 ? ' · most adults need 7–9 h; short sleep often means more cravings' : ' 💜'}',
              style: const TextStyle(fontSize: 11, color: LyfeColors.muted),
            ),
          ],
          const SizedBox(height: 14),
          const Text('mood', style: TextStyle(fontSize: 12, color: LyfeColors.soft)),
          const SizedBox(height: 6),
          Row(
            children: [
              for (final (value, emoji) in moods)
                Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: InkWell(
                    customBorder: const CircleBorder(),
                    onTap: () => _save({'mood': value}),
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 180),
                      width: 42,
                      height: 42,
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: t.mood == value ? LyfeColors.violet.withValues(alpha: 0.35) : LyfeColors.field,
                        border: t.mood == value ? Border.all(color: LyfeColors.violet, width: 2) : null,
                      ),
                      child: Text(emoji, style: const TextStyle(fontSize: 20)),
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 14),
          _scale('⚡ energy', t.energy, 'low', 'high', 'energy'),
          const SizedBox(height: 12),
          _scale('🌧️ stress', t.stress, 'calm', 'very', 'stress'),
          const SizedBox(height: 12),
          const Text('🎈 bloating', style: TextStyle(fontSize: 12, color: LyfeColors.soft)),
          const SizedBox(height: 6),
          Wrap(spacing: 6, children: [
            for (final (i, label) in const [(0, 'none'), (1, 'a little'), (2, 'a lot'), (3, 'very')])
              ChoiceChip(
                label: Text(label),
                selected: t.bloating == i,
                showCheckmark: false,
                selectedColor: LyfeColors.cyan,
                backgroundColor: LyfeColors.field,
                side: BorderSide.none,
                shape: const StadiumBorder(),
                visualDensity: VisualDensity.compact,
                labelStyle: TextStyle(fontSize: 12, color: t.bloating == i ? LyfeColors.bgDeep : LyfeColors.soft),
                onSelected: (_) => _save({'bloating': i}),
              ),
          ]),
          if ((t.stress ?? 0) >= 4) ...[
            const SizedBox(height: 10),
            const Text(
              'Stressful day. A short walk, water and a proper meal help more than skipping food. '
              'If stress stays high for weeks, talking to someone you trust really helps.',
              style: TextStyle(fontSize: 12, color: LyfeColors.lavender, height: 1.4),
            ),
          ],
        ],
      ),
    );
  }
}
