import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../app/theme.dart';
import 'checkin.dart' show dayKey;

/// Body measurements (stored in cm, shown in inches or cm).
/// The tape shows fat loss and muscle gain that the scale hides.
const measureParts = <(String, String, String)>[
  ('waist_cm', 'waist', 'at the belly button, relaxed'),
  ('hip_cm', 'hips', 'widest part of the hips'),
  ('chest_cm', 'chest', 'across the fullest part'),
  ('arm_cm', 'arm', 'biggest part of the upper arm, relaxed'),
  ('thigh_cm', 'thigh', 'biggest part of one thigh'),
  ('neck_cm', 'neck', 'just below the Adam’s apple'),
];

const cmPerInch = 2.54;

double toUnit(double cm, String unit) => unit == 'in' ? cm / cmPerInch : cm;
double fromUnit(double v, String unit) => unit == 'in' ? v * cmPerInch : v;

class Measurement {
  const Measurement(this.day, this.values);
  final DateTime day;
  final Map<String, double> values; // cm

  factory Measurement.fromRow(Map<String, dynamic> r) => Measurement(
        DateTime.parse(r['measured_on'] as String),
        {
          for (final (k, _, _) in measureParts)
            if (r[k] is num) k: (r[k] as num).toDouble(),
        },
      );
}

/// Change in cm for one body part: latest vs the oldest entry that has it.
double? changeCm(List<Measurement> history, String part) {
  final withPart = history.where((m) => m.values.containsKey(part)).toList()
    ..sort((a, b) => a.day.compareTo(b.day));
  if (withPart.length < 2) return null;
  return withPart.last.values[part]! - withPart.first.values[part]!;
}

/// Waist ÷ height. Under 0.5 is the common "healthy" guide (NICE, UK).
({double ratio, String note})? waistToHeight(double? waistCm, double? heightCm) {
  if (waistCm == null || heightCm == null || heightCm <= 0) return null;
  final r = waistCm / heightCm;
  final note = r < 0.4
      ? 'below 0.4: on the very low side'
      : r < 0.5
          ? 'under 0.5: healthy range'
          : r < 0.6
              ? '0.5–0.6: a bit high, worth bringing down'
              : '0.6+: high, linked to health risks; a doctor can help';
  return (ratio: r, note: note);
}

class MeasurementsRepository {
  SupabaseClient get _db => Supabase.instance.client;

  Future<({List<Measurement> history, String unit, double? heightCm})> load() async {
    final r = await Future.wait<Object?>([
      _db.from('body_measurements').select().order('measured_on').limit(60),
      _db.from('profiles').select('height_cm, measure_unit').eq('id', _db.auth.currentUser!.id).single(),
    ]);
    final p = r[1] as Map<String, dynamic>;
    return (
      history: [for (final row in (r[0] as List).cast<Map<String, dynamic>>()) Measurement.fromRow(row)],
      unit: p['measure_unit'] as String? ?? 'in',
      heightCm: (p['height_cm'] as num?)?.toDouble(),
    );
  }

  /// One entry per day: measuring again the same day replaces it.
  Future<void> save(Map<String, double> cm) {
    final now = DateTime.now();
    return _db.from('body_measurements').upsert({
      'measured_on': dayKey(DateTime(now.year, now.month, now.day)),
      ...cm,
    }, onConflict: 'user_id,measured_on');
  }

  Future<void> setUnit(String unit) =>
      _db.from('profiles').update({'measure_unit': unit}).eq('id', _db.auth.currentUser!.id);
}

/// Rhythm card: latest measurements, changes, waist-to-height ratio.
class MeasurementsCard extends StatefulWidget {
  const MeasurementsCard({super.key});

  @override
  State<MeasurementsCard> createState() => _MeasurementsCardState();
}

class _MeasurementsCardState extends State<MeasurementsCard> {
  final _repo = MeasurementsRepository();
  List<Measurement> _history = [];
  String _unit = 'in';
  double? _heightCm;
  bool _loaded = false;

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
          _history = d.history;
          _unit = d.unit;
          _heightCm = d.heightCm;
          _loaded = true;
        });
      }
    } catch (_) {
      if (mounted) setState(() => _loaded = true);
    }
  }

  String _fmt(double cm) => toUnit(cm, _unit).toStringAsFixed(1);

  Future<void> _open() async {
    final saved = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      backgroundColor: LyfeColors.surface,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(28))),
      builder: (_) => _MeasureSheet(repo: _repo, unit: _unit, last: _history.isEmpty ? null : _history.last),
    );
    if (saved == true) _load();
  }

  @override
  Widget build(BuildContext context) {
    final latest = <String, double>{};
    for (final m in _history) {
      latest.addAll(m.values); // newest wins
    }
    final wth = waistToHeight(latest['waist_cm'], _heightCm);
    final waistChange = changeCm(_history, 'waist_cm');

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(color: LyfeColors.surface, borderRadius: BorderRadius.circular(24)),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Text('📏 measurements', style: lyfeDisplay(18)),
          const Spacer(),
          TextButton(onPressed: _open, child: const Text('+ measure')),
        ]),
        if (!_loaded)
          const Padding(padding: EdgeInsets.all(8), child: LinearProgressIndicator(minHeight: 2))
        else if (latest.isEmpty)
          const Text(
            'Measure waist, hips, arms… every 2–4 weeks. The tape shows fat loss and muscle gain '
            'even when the scale doesn’t move (great for "lose fat + build muscle").',
            style: TextStyle(fontSize: 12, color: LyfeColors.muted, height: 1.4),
          )
        else ...[
          Wrap(spacing: 8, runSpacing: 8, children: [
            for (final (k, label, _) in measureParts)
              if (latest[k] != null)
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                  decoration: BoxDecoration(color: LyfeColors.field, borderRadius: BorderRadius.circular(14)),
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text('${_fmt(latest[k]!)} $_unit', style: const TextStyle(fontWeight: FontWeight.w700)),
                    Text(
                      () {
                        final c = changeCm(_history, k);
                        if (c == null || c.abs() < 0.1) return label;
                        return '$label ${c < 0 ? '↓' : '↑'} ${toUnit(c.abs(), _unit).toStringAsFixed(1)}';
                      }(),
                      style: const TextStyle(fontSize: 11, color: LyfeColors.muted),
                    ),
                  ]),
                ),
          ]),
          if (wth != null) ...[
            const SizedBox(height: 10),
            Text('waist ÷ height: ${wth.ratio.toStringAsFixed(2)} · ${wth.note}',
                style: TextStyle(fontSize: 12, color: wth.ratio < 0.5 ? LyfeColors.mint : const Color(0xFFFFC7A8))),
          ],
          if (waistChange != null && waistChange <= -1)
            const Padding(
              padding: EdgeInsets.only(top: 6),
              child: Text('Waist going down 🎉 That’s fat loss, even on weeks the scale is stubborn.',
                  style: TextStyle(fontSize: 12, color: LyfeColors.lime)),
            ),
          const SizedBox(height: 4),
          Text('last measured ${_history.last.day.day}/${_history.last.day.month}',
              style: const TextStyle(fontSize: 11, color: LyfeColors.muted)),
        ],
      ]),
    );
  }
}

class _MeasureSheet extends StatefulWidget {
  const _MeasureSheet({required this.repo, required this.unit, this.last});
  final MeasurementsRepository repo;
  final String unit;
  final Measurement? last;

  @override
  State<_MeasureSheet> createState() => _MeasureSheetState();
}

class _MeasureSheetState extends State<_MeasureSheet> {
  late String _unit = widget.unit;
  final _c = {for (final (k, _, _) in measureParts) k: TextEditingController()};
  bool _saving = false;

  @override
  void dispose() {
    for (final c in _c.values) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _switchUnit(String u) async {
    // convert anything already typed
    for (final c in _c.values) {
      final v = double.tryParse(c.text.trim());
      if (v != null) c.text = toUnit(fromUnit(v, _unit), u).toStringAsFixed(1);
    }
    setState(() => _unit = u);
    try {
      await widget.repo.setUnit(u);
    } catch (_) {}
  }

  Future<void> _save() async {
    final cm = <String, double>{};
    for (final (k, _, _) in measureParts) {
      final v = double.tryParse(_c[k]!.text.trim());
      if (v == null) continue;
      final asCm = fromUnit(v, _unit);
      if (asCm < 10 || asCm > 250) {
        ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text('$k looks wrong. Check the number and the unit (in / cm).')));
        return;
      }
      cm[k] = double.parse(asCm.toStringAsFixed(1));
    }
    if (cm.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Type at least one measurement.')));
      return;
    }
    setState(() => _saving = true);
    try {
      await widget.repo.save(cm);
      if (mounted) Navigator.pop(context, true);
    } catch (_) {
      if (mounted) {
        setState(() => _saving = false);
        ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text("Couldn't save. Run the latest database step, then try again.")));
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.fromLTRB(20, 20, 20, 20 + MediaQuery.of(context).viewInsets.bottom),
      child: SingleChildScrollView(
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Row(children: [
            Text('measure', style: lyfeDisplay(22)),
            const Spacer(),
            SegmentedButton<String>(
              segments: const [
                ButtonSegment(value: 'in', label: Text('inches')),
                ButtonSegment(value: 'cm', label: Text('cm')),
              ],
              selected: {_unit},
              showSelectedIcon: false,
              onSelectionChanged: (s) => _switchUnit(s.first),
            ),
          ]),
          const SizedBox(height: 6),
          const Text(
            'Fill only what you want. Same time of day, before eating, tape snug but not tight.',
            style: TextStyle(fontSize: 12, color: LyfeColors.muted),
          ),
          const SizedBox(height: 12),
          for (final (k, label, how) in measureParts)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: TextField(
                controller: _c[k],
                keyboardType: const TextInputType.numberWithOptions(decimal: true),
                inputFormatters: [FilteringTextInputFormatter.allow(RegExp(r'[0-9.]'))],
                decoration: InputDecoration(
                  labelText: label,
                  helperText: how,
                  suffixText: _unit,
                  hintText: widget.last?.values[k] == null
                      ? null
                      : 'last: ${toUnit(widget.last!.values[k]!, _unit).toStringAsFixed(1)}',
                ),
              ),
            ),
          const SizedBox(height: 8),
          FilledButton(
            onPressed: _saving ? null : _save,
            style: FilledButton.styleFrom(
              minimumSize: const Size.fromHeight(52),
              backgroundColor: LyfeColors.ctaStart,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
            ),
            child: Text(_saving ? 'saving…' : 'save measurements'),
          ),
        ]),
      ),
    );
  }
}
