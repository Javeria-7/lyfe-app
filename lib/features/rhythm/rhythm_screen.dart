import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';

import '../../app/theme.dart';
import '../../widgets/gradient_button.dart';
import '../cycle/cycle_card.dart';
import 'checkin.dart';
import 'measurements.dart';
import 'rhythm_repository.dart';
import 'weight_trend.dart';

/// Screen 13 · Rhythm: weight trend (with water-weight check) and workouts.
class RhythmScreen extends StatefulWidget {
  const RhythmScreen({super.key});

  @override
  State<RhythmScreen> createState() => _RhythmScreenState();
}

class _RhythmScreenState extends State<RhythmScreen> {
  final _repo = RhythmRepository();
  final _checkins = CheckinRepository();
  RhythmData? _data;
  CheckinData? _checkin;
  String? _error;

  static const kinds = [
    ('full_body', 'full body'), ('legs', 'legs'), ('glutes', 'glutes'), ('push', 'push'),
    ('pull', 'pull'), ('upper', 'upper'), ('core', 'core / abs'), ('hiit', 'HIIT'),
    ('cardio', 'cardio'), ('walk', 'walk'), ('yoga', 'yoga'), ('pilates', 'pilates'),
    ('stretch', 'stretch'), ('dance', 'dance'), ('sports', 'sports'), ('rest', 'rest'),
  ];

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    _loadCheckin();
    try {
      final d = await _repo.load();
      if (mounted) setState(() {
        _data = d;
        _error = null;
      });
    } catch (_) {
      if (mounted) setState(() => _error = "Couldn't load. Pull down to try again.");
    }
  }

  Future<void> _loadCheckin() async {
    try {
      final c = await _checkins.load();
      if (mounted) setState(() => _checkin = c);
    } catch (_) {
      // cards stay hidden until the database step is done
    }
  }

  Future<void> _sheet(Widget child) async {
    final saved = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      backgroundColor: LyfeColors.surface,
      shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(28))),
      builder: (_) => child,
    );
    if (saved == true) _load();
  }

  @override
  Widget build(BuildContext context) {
    final d = _data;
    return SafeArea(
      child: RefreshIndicator(
        onRefresh: _load,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 24),
          children: [
            Text('your rhythm', style: lyfeDisplay(26)),
            const SizedBox(height: 16),
            if (_error != null)
              Text(_error!, style: const TextStyle(color: LyfeColors.soft))
            else if (d == null)
              const Padding(
                  padding: EdgeInsets.only(top: 60),
                  child: Center(child: CircularProgressIndicator()))
            else ...[
              if (_checkin != null) ...[
                CheckinCard(data: _checkin!, onChanged: _loadCheckin),
                const SizedBox(height: 12),
                StepsCard(data: _checkin!, onChanged: _loadCheckin),
                const SizedBox(height: 12),
              ],
              _WeightCard(
                weights: d.weights,
                onLog: () => _sheet(_WeightSheet(repo: _repo)),
              ),
              const SizedBox(height: 8),
              TextButton.icon(
                onPressed: () => context.go('/maintenance'),
                icon: const Icon(Icons.local_fire_department_outlined, color: LyfeColors.lime),
                label: const Text('find my real maintenance →',
                    style: TextStyle(color: LyfeColors.lime, fontWeight: FontWeight.w700)),
              ),
              const SizedBox(height: 8),
              const MeasurementsCard(),
              if (d.alert != null) ...[
                const SizedBox(height: 12),
                _WaterAlertCard(alert: d.alert!),
              ],
              if (d.cycleSync) ...[
                const SizedBox(height: 12),
                CycleCard(cycleLengthSetting: d.cycleLength),
              ],
              const SizedBox(height: 12),
              _WorkoutCard(
                workouts: d.workouts,
                onLog: () => _sheet(_WorkoutSheet(repo: _repo)),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

// ---------------- Weight ----------------

class _WeightCard extends StatelessWidget {
  const _WeightCard({required this.weights, required this.onLog});

  final List<WeightPoint> weights;
  final VoidCallback onLog;

  @override
  Widget build(BuildContext context) {
    final trend = trendLine(weights);
    final change = recentChange(weights);
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(color: LyfeColors.surface, borderRadius: BorderRadius.circular(24)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: _stat('last weigh-in',
                    weights.isEmpty ? '–' : '${weights.last.kg.toStringAsFixed(1)} kg',
                    const Color(0xFFFFC7A8)),
              ),
              Expanded(
                child: _stat('your real trend',
                    trend.isEmpty ? '–' : '${trend.last.toStringAsFixed(1)} kg', LyfeColors.lavender),
              ),
            ],
          ),
          const SizedBox(height: 12),
          if (weights.length >= 2)
            SizedBox(
              height: 110,
              child: CustomPaint(painter: _WeightChart(weights, trend)),
            )
          else
            const Text('Weigh in a few mornings and your trend line appears here.',
                style: TextStyle(fontSize: 13, color: LyfeColors.soft)),
          const SizedBox(height: 8),
          Row(
            children: [
              Expanded(
                child: Text(
                  change == null
                      ? 'tip: weigh at the same time, after waking'
                      : '${change >= 0 ? '+' : ''}${change.toStringAsFixed(1)} kg trend in 2 weeks',
                  style: const TextStyle(fontSize: 12, color: LyfeColors.muted),
                ),
              ),
              TextButton.icon(
                onPressed: onLog,
                icon: const Icon(Icons.add_rounded, color: LyfeColors.lime),
                label: const Text('log weight',
                    style: TextStyle(color: LyfeColors.lime, fontWeight: FontWeight.w700)),
              ),
            ],
          ),
        ],
      ),
    );
  }

  static Widget _stat(String label, String value, Color color) => Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label, style: const TextStyle(fontSize: 12, color: LyfeColors.muted)),
          Text(value, style: lyfeDisplay(26, color: color)),
        ],
      );
}

class _WeightChart extends CustomPainter {
  _WeightChart(this.points, this.trend);

  final List<WeightPoint> points;
  final List<double> trend;

  @override
  void paint(Canvas canvas, Size size) {
    final all = [...points.map((p) => p.kg), ...trend];
    var lo = all.reduce((a, b) => a < b ? a : b) - 0.3;
    var hi = all.reduce((a, b) => a > b ? a : b) + 0.3;
    if (hi - lo < 1) {
      final mid = (hi + lo) / 2;
      lo = mid - 0.5;
      hi = mid + 0.5;
    }
    double x(int i) => points.length == 1 ? size.width / 2 : i * size.width / (points.length - 1);
    double y(double kg) => size.height - (kg - lo) / (hi - lo) * size.height;

    final line = Path()..moveTo(x(0), y(trend[0]));
    for (var i = 1; i < trend.length; i++) {
      line.lineTo(x(i), y(trend[i]));
    }
    canvas.drawPath(
        line,
        Paint()
          ..color = LyfeColors.violet
          ..style = PaintingStyle.stroke
          ..strokeWidth = 3
          ..strokeCap = StrokeCap.round);

    for (var i = 0; i < points.length; i++) {
      final last = i == points.length - 1;
      canvas.drawCircle(Offset(x(i), y(points[i].kg)), last ? 5 : 3.5,
          Paint()..color = last ? LyfeColors.peach : const Color(0xFF6E6280));
    }
  }

  @override
  bool shouldRepaint(_WeightChart old) => old.points != points;
}

class _WaterAlertCard extends StatelessWidget {
  const _WaterAlertCard({required this.alert});

  final WaterWeightAlert alert;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
          color: const Color(0xFF2A2119), borderRadius: BorderRadius.circular(22)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('+${alert.jumpKg.toStringAsFixed(1)} kg overnight? likely water, not fat',
              style: const TextStyle(fontWeight: FontWeight.w700, color: Color(0xFFFFD3BA))),
          const SizedBox(height: 6),
          const Text("A kilo of real fat in one night isn't realistic.",
              style: TextStyle(fontSize: 13, color: Color(0xFFF0D9CB))),
          if (alert.reasons.isNotEmpty) ...[
            const SizedBox(height: 8),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                for (final r in alert.reasons)
                  Chip(
                    label: Text(r, style: const TextStyle(fontSize: 12, color: Color(0xFFFFD3BA))),
                    backgroundColor: const Color(0xFF3A2A1E),
                    side: BorderSide.none,
                    shape: const StadiumBorder(),
                    visualDensity: VisualDensity.compact,
                  ),
              ],
            ),
          ],
          const SizedBox(height: 8),
          const Text('Usually settles in 1–3 days. Watch the line, not the dot.',
              style: TextStyle(fontSize: 12, color: Color(0xFFD9C2B3))),
        ],
      ),
    );
  }
}

class _WeightSheet extends StatefulWidget {
  const _WeightSheet({required this.repo});
  final RhythmRepository repo;

  @override
  State<_WeightSheet> createState() => _WeightSheetState();
}

class _WeightSheetState extends State<_WeightSheet> {
  final _kg = TextEditingController();
  bool _saving = false;

  @override
  void dispose() {
    _kg.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final kg = double.tryParse(_kg.text.trim());
    if (kg == null || kg <= 30 || kg >= 300) {
      ScaffoldMessenger.of(context)
          .showSnackBar(const SnackBar(content: Text('Enter your weight in kg, e.g. 64.5')));
      return;
    }
    setState(() => _saving = true);
    try {
      await widget.repo.addWeight(kg);
      if (mounted) Navigator.pop(context, true);
    } catch (_) {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.of(context).viewInsets.bottom),
      child: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(22),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text("today's weight", style: lyfeDisplay(22)),
              const SizedBox(height: 14),
              TextField(
                controller: _kg,
                autofocus: true,
                keyboardType: const TextInputType.numberWithOptions(decimal: true),
                inputFormatters: [FilteringTextInputFormatter.allow(RegExp(r'[0-9.]'))],
                textAlign: TextAlign.center,
                style: lyfeDisplay(28),
                decoration: const InputDecoration(suffixText: 'kg'),
              ),
              const SizedBox(height: 18),
              GradientButton(label: 'Save', loading: _saving, onPressed: _save),
            ],
          ),
        ),
      ),
    );
  }
}

// ---------------- Workouts ----------------

class _WorkoutCard extends StatelessWidget {
  const _WorkoutCard({required this.workouts, required this.onLog});

  final List<WorkoutEntry> workouts;
  final VoidCallback onLog;

  @override
  Widget build(BuildContext context) {
    final now = DateTime.now();
    final monday = DateTime(now.year, now.month, now.day).subtract(Duration(days: now.weekday - 1));
    const letters = ['M', 'T', 'W', 'T', 'F', 'S', 'S'];

    String? kindOn(DateTime day) => workouts
        .where((w) => w.date.year == day.year && w.date.month == day.month && w.date.day == day.day)
        .map((w) => w.kind)
        .firstOrNull;

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(color: LyfeColors.surface, borderRadius: BorderRadius.circular(24)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Text('this week', style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700)),
          const SizedBox(height: 10),
          Row(
            children: [
              for (var i = 0; i < 7; i++)
                Expanded(
                  child: Builder(builder: (context) {
                    final day = monday.add(Duration(days: i));
                    final kind = kindOn(day);
                    final isToday = day.day == now.day && day.month == now.month;
                    return Column(
                      children: [
                        Text(letters[i],
                            style: TextStyle(
                                fontSize: 11,
                                fontWeight: isToday ? FontWeight.w800 : FontWeight.w500,
                                color: isToday ? LyfeColors.text : LyfeColors.muted)),
                        const SizedBox(height: 4),
                        Container(
                          margin: const EdgeInsets.symmetric(horizontal: 2),
                          padding: const EdgeInsets.symmetric(vertical: 5),
                          decoration: BoxDecoration(
                            color: kind == null
                                ? Colors.transparent
                                : kind == 'rest'
                                    ? LyfeColors.surfaceHigh
                                    : LyfeColors.lime,
                            border: kind == null ? Border.all(color: LyfeColors.border) : null,
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: Center(
                            child: Text(
                              kind == null ? '–' : kind.replaceAll('_', ' '),
                              maxLines: 1,
                              overflow: TextOverflow.fade,
                              softWrap: false,
                              style: TextStyle(
                                  fontSize: 10,
                                  fontWeight: FontWeight.w700,
                                  color: kind == null || kind == 'rest'
                                      ? LyfeColors.muted
                                      : LyfeColors.bgDeep),
                            ),
                          ),
                        ),
                      ],
                    );
                  }),
                ),
            ],
          ),
          const SizedBox(height: 12),
          GradientButton(label: "Log today's workout", icon: Icons.fitness_center, onPressed: onLog),
        ],
      ),
    );
  }
}

class _WorkoutSheet extends StatefulWidget {
  const _WorkoutSheet({required this.repo});
  final RhythmRepository repo;

  @override
  State<_WorkoutSheet> createState() => _WorkoutSheetState();
}

class _WorkoutSheetState extends State<_WorkoutSheet> {
  String _kind = 'full_body';
  String _place = 'gym';
  final _duration = TextEditingController();

  /// Ready-made no-equipment routines. "reps" means seconds for timed moves.
  static const _homePlans = <String, List<(String, int, int)>>{
    'full body (beginner)': [
      ('Squats', 3, 15), ('Push-ups (knees OK)', 3, 10), ('Glute bridges', 3, 15),
      ('Plank (seconds)', 3, 30), ('Reverse lunges (each leg)', 3, 10), ('Jumping jacks (seconds)', 3, 30),
    ],
    'glutes & legs': [
      ('Glute bridges', 3, 20), ('Sumo squats', 3, 15), ('Donkey kicks (each leg)', 3, 15),
      ('Fire hydrants (each leg)', 3, 15), ('Step-ups on stairs (each leg)', 3, 12), ('Wall sit (seconds)', 3, 40),
    ],
    'upper body': [
      ('Push-ups (knees OK)', 3, 12), ('Chair dips', 3, 12), ('Pike push-ups', 3, 8),
      ('Superman hold (seconds)', 3, 20), ('Water-bottle rows (each arm)', 3, 15),
    ],
    'core / abs': [
      ('Plank (seconds)', 3, 40), ('Dead bug (each side)', 3, 10), ('Bicycle crunches', 3, 20),
      ('Side plank (seconds, each side)', 2, 25), ('Leg raises', 3, 12),
    ],
    '15-min HIIT': [
      ('Jumping jacks (seconds)', 3, 40), ('Squat jumps', 3, 12), ('Mountain climbers (seconds)', 3, 30),
      ('High knees (seconds)', 3, 30), ('Burpees', 3, 8),
    ],
  };

  void _usePlan(String name) {
    setState(() {
      _exercises
        ..clear()
        ..addAll([for (final (n, sets, reps) in _homePlans[name]!) Exercise(name: n, sets: sets, reps: reps)]);
      final kind = switch (name) {
        'glutes & legs' => 'glutes',
        'upper body' => 'upper',
        'core / abs' => 'core',
        '15-min HIIT' => 'hiit',
        _ => 'full_body',
      };
      _kind = kind;
      if (_duration.text.isEmpty) _duration.text = name == '15-min HIIT' ? '15' : '25';
    });
  }
  final List<Exercise> _exercises = [];
  bool _saving = false;

  @override
  void dispose() {
    _duration.dispose();
    super.dispose();
  }

  Future<void> _copyLast() async {
    final last = await widget.repo.lastExercises(_kind);
    if (!mounted) return;
    if (last.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('No earlier ${_kind.replaceAll('_', ' ')} day yet.')));
      return;
    }
    setState(() => _exercises
      ..clear()
      ..addAll(last));
  }

  Future<void> _save() async {
    setState(() => _saving = true);
    try {
      await widget.repo.addWorkout(
        kind: _kind,
        place: _kind == 'rest' ? null : _place,
        durationMin: int.tryParse(_duration.text.trim()),
        exercises: _exercises,
      );
      if (mounted) Navigator.pop(context, true);
    } catch (_) {
      if (mounted) setState(() => _saving = false);
    }
  }

  Widget _exerciseRow(Exercise e) {
    Widget numField(String label, String init, ValueChanged<String> onChanged) => SizedBox(
          width: 56,
          child: TextFormField(
            initialValue: init,
            keyboardType: TextInputType.number,
            textAlign: TextAlign.center,
            onChanged: onChanged,
            decoration: InputDecoration(labelText: label, isDense: true),
          ),
        );
    return Padding(
      key: ObjectKey(e), // keeps each row's text with the right exercise
      padding: const EdgeInsets.only(bottom: 8),
      child: Row(
        children: [
          Expanded(
            child: TextFormField(
              initialValue: e.name,
              onChanged: (v) => e.name = v,
              decoration: const InputDecoration(labelText: 'exercise', isDense: true),
            ),
          ),
          const SizedBox(width: 6),
          numField('sets', '${e.sets}', (v) => e.sets = int.tryParse(v) ?? e.sets),
          const SizedBox(width: 6),
          numField(e.name.contains('seconds') ? 'secs' : 'reps', '${e.reps}',
              (v) => e.reps = int.tryParse(v) ?? e.reps),
          const SizedBox(width: 6),
          numField('kg', e.kg?.toStringAsFixed(0) ?? '', (v) => e.kg = double.tryParse(v)),
          IconButton(
            tooltip: 'Remove',
            onPressed: () => setState(() => _exercises.remove(e)),
            icon: const Icon(Icons.close_rounded, size: 18, color: LyfeColors.muted),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isRest = _kind == 'rest';
    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.of(context).viewInsets.bottom),
      child: SafeArea(
        child: ConstrainedBox(
          constraints: BoxConstraints(maxHeight: MediaQuery.of(context).size.height * 0.9),
          child: ListView(
            shrinkWrap: true,
            padding: const EdgeInsets.all(22),
            children: [
              Text('what did you do?', style: lyfeDisplay(22)),
              const Text('gym, home, a walk or a rest day: it all counts',
                  style: TextStyle(fontSize: 12, color: LyfeColors.muted)),
              const SizedBox(height: 12),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final (value, label) in _RhythmScreenState.kinds)
                    ChoiceChip(
                      label: Text(label),
                      selected: _kind == value,
                      onSelected: (_) => setState(() {
                        _kind = value;
                        _exercises.clear(); // each kind keeps its own list
                      }),
                      showCheckmark: false,
                      selectedColor: LyfeColors.lime,
                      backgroundColor: LyfeColors.field,
                      side: BorderSide.none,
                      shape: const StadiumBorder(),
                      labelStyle: TextStyle(
                          color: _kind == value ? LyfeColors.bgDeep : LyfeColors.soft,
                          fontWeight: FontWeight.w700),
                    ),
                ],
              ),
              if (!isRest) ...[
                const SizedBox(height: 14),
                SegmentedButton<String>(
                  segments: const [
                    ButtonSegment(value: 'gym', label: Text('🏋️ gym')),
                    ButtonSegment(value: 'home', label: Text('🏠 home')),
                    ButtonSegment(value: 'outdoor', label: Text('🌳 outside')),
                  ],
                  selected: {_place},
                  showSelectedIcon: false,
                  onSelectionChanged: (v) => setState(() => _place = v.first),
                ),
                if (_place == 'home') ...[
                  const SizedBox(height: 12),
                  const Text('no equipment? pick a ready routine:',
                      style: TextStyle(fontSize: 12, color: LyfeColors.muted)),
                  const SizedBox(height: 6),
                  Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    children: [
                      for (final name in _homePlans.keys)
                        ActionChip(
                          label: Text(name, style: const TextStyle(fontSize: 12)),
                          avatar: const Icon(Icons.home_rounded, size: 16, color: LyfeColors.mint),
                          backgroundColor: LyfeColors.field,
                          side: BorderSide.none,
                          shape: const StadiumBorder(),
                          onPressed: () => _usePlan(name),
                        ),
                    ],
                  ),
                ],
                const SizedBox(height: 14),
                TextField(
                  controller: _duration,
                  keyboardType: TextInputType.number,
                  decoration: const InputDecoration(labelText: 'duration (minutes)'),
                ),
                const SizedBox(height: 14),
                Row(
                  children: [
                    const Expanded(
                        child: Text('exercises (optional)',
                            style: TextStyle(fontWeight: FontWeight.w700))),
                    TextButton(
                      onPressed: _copyLast,
                      child: Text('copy last ${_kind.replaceAll('_', ' ')} day',
                          style: const TextStyle(color: LyfeColors.lavender)),
                    ),
                  ],
                ),
                for (final e in _exercises) _exerciseRow(e),
                OutlinedButton.icon(
                  onPressed: () => setState(() => _exercises.add(Exercise())),
                  icon: const Icon(Icons.add_rounded),
                  label: const Text('add exercise'),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: LyfeColors.soft,
                    side: const BorderSide(color: LyfeColors.border),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                  ),
                ),
              ],
              const SizedBox(height: 18),
              GradientButton(
                label: isRest ? 'Save rest day' : 'Save ${_kind.replaceAll('_', ' ')} day',
                loading: _saving,
                onPressed: _save,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
