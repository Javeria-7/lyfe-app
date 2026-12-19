import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../app/theme.dart';
import 'cycle_logic.dart';

const _pink = Color(0xFFFF9BCB);
const _soft = Color(0xFFEBC9DA);

/// Cycle tracking card (shown in Rhythm when cycle syncing is on).
/// Logs when a period starts AND ends, with the time (morning / night) and flow.
class CycleCard extends StatefulWidget {
  const CycleCard({super.key, this.cycleLengthSetting});

  final int? cycleLengthSetting;

  @override
  State<CycleCard> createState() => _CycleCardState();
}

class _CycleCardState extends State<CycleCard> {
  SupabaseClient get _db => Supabase.instance.client;
  List<PeriodEntry>? _periods;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final rows = await _db
          .from('period_starts')
          .select('id, start_date, started_at, ended_at, flow')
          .order('start_date');
      if (mounted) setState(() => _periods = rows.map(PeriodEntry.fromRow).toList());
    } catch (_) {
      if (mounted) setState(() => _periods = []);
    }
  }

  void _toast(String m) => ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(m)));

  String _date(DateTime d) =>
      '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

  Future<void> _run(Future<void> Function() job) async {
    setState(() => _saving = true);
    try {
      await job();
      await _load();
    } catch (_) {
      if (mounted) _toast("Couldn't save. Check your internet.");
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _started() async {
    final r = await _askWhen(context, title: 'When did your period start?', askFlow: true);
    if (r == null) return;
    await _run(() => _db.from('period_starts').upsert({
          'start_date': _date(r.when),
          'started_at': r.when.toUtc().toIso8601String(),
          'flow': r.flow,
        }, onConflict: 'user_id,start_date'));
  }

  Future<void> _ended(PeriodEntry p) async {
    final r = await _askWhen(context, title: 'When did it end?', askFlow: false);
    if (r == null) return;
    if (r.when.isBefore(p.start)) return _toast('The end can’t be before the start.');
    await _run(() => _db
        .from('period_starts')
        .update({'ended_at': r.when.toUtc().toIso8601String()}).eq('id', p.id));
  }

  Future<void> _delete(PeriodEntry p) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        backgroundColor: LyfeColors.surface,
        title: const Text('Delete this period?'),
        content: Text('Started ${friendlyWhen(p.start)}'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Cancel')),
          TextButton(
              onPressed: () => Navigator.pop(c, true),
              child: const Text('Delete', style: TextStyle(color: LyfeColors.peach))),
        ],
      ),
    );
    if (ok == true) await _run(() => _db.from('period_starts').delete().eq('id', p.id));
  }

  Widget _button(String label, VoidCallback onTap) => FilledButton(
        onPressed: _saving ? null : onTap,
        style: FilledButton.styleFrom(
          backgroundColor: LyfeColors.pink,
          foregroundColor: LyfeColors.bgDeep,
          minimumSize: const Size.fromHeight(46),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
        ),
        child: Text(label, style: const TextStyle(fontWeight: FontWeight.w700)),
      );

  @override
  Widget build(BuildContext context) {
    final periods = _periods;
    final now = DateTime.now();
    final avgDays = periods == null ? 5 : averagePeriodDays(periods);
    final status = periods == null || periods.isEmpty
        ? null
        : computeCycle([for (final p in periods) p.start],
            setting: widget.cycleLengthSetting, periodDays: avgDays);
    final current = periods != null && periods.isNotEmpty && periods.last.isOngoing(now)
        ? periods.last
        : null;

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(color: const Color(0xFF2E1726), borderRadius: BorderRadius.circular(24)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Text('cycle', style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700, color: _pink)),
          const SizedBox(height: 8),
          if (periods == null)
            const Center(child: Padding(padding: EdgeInsets.all(12), child: CircularProgressIndicator()))
          else if (status == null)
            const Text('Log when your period starts (and ends) and Lyfe will show your phase and next date.',
                style: TextStyle(fontSize: 13, height: 1.45, color: _soft))
          else ...[
            Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Text(current != null ? 'period day ${status.day}' : 'day ${status.day}',
                    style: lyfeDisplay(30, color: const Color(0xFFFF8CC2))),
                const SizedBox(width: 10),
                if (current == null)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 4),
                    child: Text('${phaseName(status.phase)} phase',
                        style: const TextStyle(fontWeight: FontWeight.w700, color: LyfeColors.lavender)),
                  ),
              ],
            ),
            const SizedBox(height: 4),
            Text(
              current != null
                  ? 'started ${friendlyWhen(current.start)}${current.flow == null ? '' : ' · ${current.flow} flow'}'
                  : status.daysUntilNext >= 0
                      ? 'next period expected in about ${status.daysUntilNext} days'
                      : 'period expected ${-status.daysUntilNext} days ago',
              style: const TextStyle(fontSize: 13, color: _soft),
            ),
            Text('your cycle ≈ ${status.length} days · periods last ≈ $avgDays days',
                style: const TextStyle(fontSize: 12, color: LyfeColors.muted)),
            const SizedBox(height: 10),
            Text(phaseTip(current != null ? CyclePhase.period : status.phase),
                style: const TextStyle(fontSize: 13, height: 1.45, color: Color(0xFFF5E6EE))),
            if (current == null && (status.isLate || status.seeDoctor)) ...[
              const SizedBox(height: 10),
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(color: const Color(0xFF3A2A1E), borderRadius: BorderRadius.circular(14)),
                child: Text(
                  status.seeDoctor
                      ? 'No period logged for over 3 months. Please check in with a doctor.'
                      : 'Your period seems late. Stress, travel and illness can shift it. '
                          'If it could be pregnancy or this keeps happening, talk to a doctor.',
                  style: const TextStyle(fontSize: 12, height: 1.45, color: Color(0xFFFFD3BA)),
                ),
              ),
            ],
            if (current != null && now.difference(current.start).inDays >= 8) ...[
              const SizedBox(height: 10),
              const Text('Bleeding for more than 7 days is worth mentioning to a doctor.',
                  style: TextStyle(fontSize: 12, color: Color(0xFFFFD3BA))),
            ],
          ],
          const SizedBox(height: 12),
          if (current != null)
            _button('period ended', () => _ended(current))
          else
            _button('period started', _started),
          if (periods != null && periods.isNotEmpty) ...[
            const SizedBox(height: 12),
            const Text('recent', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: _pink)),
            for (final p in periods.reversed.take(4))
              Row(
                children: [
                  Expanded(
                    child: Text(
                      '${friendlyWhen(p.start)} → '
                      '${p.end != null ? '${friendlyWhen(p.end!)} · ${p.days} days' : p.isOngoing(now) ? 'now' : 'end not logged'}'
                      '${p.flow == null ? '' : ' · ${p.flow}'}',
                      style: const TextStyle(fontSize: 12, height: 1.5, color: _soft),
                    ),
                  ),
                  if (p.end == null && !p.isOngoing(now))
                    IconButton(
                      tooltip: 'Add the end',
                      visualDensity: VisualDensity.compact,
                      onPressed: _saving ? null : () => _ended(p),
                      icon: const Icon(Icons.flag_outlined, size: 18, color: _pink),
                    ),
                  IconButton(
                    tooltip: 'Delete',
                    visualDensity: VisualDensity.compact,
                    onPressed: _saving ? null : () => _delete(p),
                    icon: const Icon(Icons.delete_outline, size: 18, color: LyfeColors.muted),
                  ),
                ],
              ),
          ],
          const SizedBox(height: 4),
          const Text('Guidance only. Not a method of contraception.',
              style: TextStyle(fontSize: 11, color: LyfeColors.muted)),
        ],
      ),
    );
  }
}

/// Asks "when?" with quick choices (now, this morning, last night) or an exact date and time.
Future<({DateTime when, String? flow})?> _askWhen(BuildContext context,
        {required String title, required bool askFlow}) =>
    showModalBottomSheet<({DateTime when, String? flow})>(
      context: context,
      isScrollControlled: true,
      backgroundColor: LyfeColors.surface,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(28))),
      builder: (_) => _WhenSheet(title: title, askFlow: askFlow),
    );

class _WhenSheet extends StatefulWidget {
  const _WhenSheet({required this.title, required this.askFlow});
  final String title;
  final bool askFlow;

  @override
  State<_WhenSheet> createState() => _WhenSheetState();
}

class _WhenSheetState extends State<_WhenSheet> {
  late DateTime _when = DateTime.now();
  String _choice = 'now';
  String? _flow;

  DateTime _at(DateTime day, int hour) => DateTime(day.year, day.month, day.day, hour);

  Future<void> _pickExact() async {
    final now = DateTime.now();
    final d = await showDatePicker(
      context: context,
      initialDate: _when,
      firstDate: now.subtract(const Duration(days: 365)),
      lastDate: now,
    );
    if (d == null || !mounted) return;
    final t = await showTimePicker(context: context, initialTime: TimeOfDay.fromDateTime(_when));
    if (t == null) return;
    final picked = DateTime(d.year, d.month, d.day, t.hour, t.minute);
    setState(() {
      _when = picked.isAfter(now) ? now : picked;
      _choice = 'exact';
    });
  }

  Widget _chip(String id, String label, DateTime Function() when) => ChoiceChip(
        label: Text(label),
        selected: _choice == id,
        showCheckmark: false,
        selectedColor: LyfeColors.pink,
        backgroundColor: LyfeColors.field,
        side: BorderSide.none,
        shape: const StadiumBorder(),
        labelStyle: TextStyle(color: _choice == id ? LyfeColors.bgDeep : LyfeColors.soft),
        onSelected: (_) => setState(() {
          _choice = id;
          _when = when();
        }),
      );

  @override
  Widget build(BuildContext context) {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final yesterday = today.subtract(const Duration(days: 1));
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(22, 22, 22, 18),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(widget.title, style: lyfeDisplay(22)),
            const SizedBox(height: 14),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                _chip('now', 'just now', DateTime.now),
                if (now.hour >= 9) _chip('morning', 'this morning', () => _at(today, 8)),
                if (now.hour >= 15) _chip('afternoon', 'this afternoon', () => _at(today, 14)),
                _chip('night', 'last night', () => _at(yesterday, 23)),
                ActionChip(
                  label: Text(_choice == 'exact' ? friendlyWhen(_when) : 'pick date & time'),
                  avatar: const Icon(Icons.edit_calendar_outlined, size: 16, color: _pink),
                  backgroundColor: _choice == 'exact' ? LyfeColors.pink.withValues(alpha: 0.3) : LyfeColors.field,
                  side: BorderSide.none,
                  shape: const StadiumBorder(),
                  onPressed: _pickExact,
                ),
              ],
            ),
            const SizedBox(height: 8),
            Text('saving: ${friendlyWhen(_when)}', style: const TextStyle(fontSize: 12, color: LyfeColors.muted)),
            if (widget.askFlow) ...[
              const SizedBox(height: 16),
              const Text('flow (optional)', style: TextStyle(fontWeight: FontWeight.w700)),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                children: [
                  for (final f in const ['spotting', 'light', 'medium', 'heavy'])
                    ChoiceChip(
                      label: Text(f),
                      selected: _flow == f,
                      showCheckmark: false,
                      selectedColor: LyfeColors.lavender,
                      backgroundColor: LyfeColors.field,
                      side: BorderSide.none,
                      shape: const StadiumBorder(),
                      labelStyle: TextStyle(color: _flow == f ? LyfeColors.bgDeep : LyfeColors.soft),
                      onSelected: (on) => setState(() => _flow = on ? f : null),
                    ),
                ],
              ),
            ],
            const SizedBox(height: 18),
            FilledButton(
              onPressed: () => Navigator.pop(context, (when: _when, flow: _flow)),
              style: FilledButton.styleFrom(
                backgroundColor: LyfeColors.pink,
                foregroundColor: LyfeColors.bgDeep,
                minimumSize: const Size.fromHeight(48),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
              ),
              child: const Text('save', style: TextStyle(fontWeight: FontWeight.w700)),
            ),
          ],
        ),
      ),
    );
  }
}
