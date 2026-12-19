import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../app/theme.dart';
import 'cycle_logic.dart';

/// Cycle tracking card (shown in Rhythm when cycle syncing is on).
class CycleCard extends StatefulWidget {
  const CycleCard({super.key, this.cycleLengthSetting});

  final int? cycleLengthSetting;

  @override
  State<CycleCard> createState() => _CycleCardState();
}

class _CycleCardState extends State<CycleCard> {
  SupabaseClient get _db => Supabase.instance.client;
  List<DateTime>? _starts;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final rows = await _db.from('period_starts').select('start_date').order('start_date');
      if (mounted) {
        setState(() => _starts =
            rows.map((r) => DateTime.parse(r['start_date'] as String)).toList());
      }
    } catch (_) {
      if (mounted) setState(() => _starts = []);
    }
  }

  Future<void> _logStart(DateTime date) async {
    setState(() => _saving = true);
    final d = '${date.year}-${date.month.toString().padLeft(2, '0')}-${date.day.toString().padLeft(2, '0')}';
    try {
      await _db
          .from('period_starts')
          .upsert({'start_date': d}, onConflict: 'user_id,start_date', ignoreDuplicates: true);
      await _load();
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(const SnackBar(content: Text("Couldn't save. Check your internet.")));
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _pickDate() async {
    final now = DateTime.now();
    final picked = await showDatePicker(
      context: context,
      initialDate: now,
      firstDate: now.subtract(const Duration(days: 365)),
      lastDate: now,
      helpText: 'When did your period start?',
    );
    if (picked != null) _logStart(picked);
  }

  @override
  Widget build(BuildContext context) {
    final starts = _starts;
    final status = starts == null ? null : computeCycle(starts, setting: widget.cycleLengthSetting);

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
          color: const Color(0xFF2E1726), borderRadius: BorderRadius.circular(24)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Text('cycle', style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700, color: Color(0xFFFF9BCB))),
          const SizedBox(height: 8),
          if (starts == null)
            const Center(child: Padding(padding: EdgeInsets.all(12), child: CircularProgressIndicator()))
          else if (status == null)
            const Text('Log when your last period started and Lyfe will show your phase and next date.',
                style: TextStyle(fontSize: 13, height: 1.45, color: Color(0xFFEBC9DA)))
          else ...[
            Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Text('day ${status.day}', style: lyfeDisplay(30, color: const Color(0xFFFF8CC2))),
                const SizedBox(width: 10),
                Padding(
                  padding: const EdgeInsets.only(bottom: 4),
                  child: Text('${phaseName(status.phase)} phase',
                      style: const TextStyle(fontWeight: FontWeight.w700, color: LyfeColors.lavender)),
                ),
              ],
            ),
            const SizedBox(height: 4),
            Text(
              status.daysUntilNext >= 0
                  ? 'next period expected in about ${status.daysUntilNext} days'
                  : 'period expected ${-status.daysUntilNext} days ago',
              style: const TextStyle(fontSize: 13, color: Color(0xFFEBC9DA)),
            ),
            const SizedBox(height: 10),
            Text(phaseTip(status.phase),
                style: const TextStyle(fontSize: 13, height: 1.45, color: Color(0xFFF5E6EE))),
            if (status.isLate || status.seeDoctor) ...[
              const SizedBox(height: 10),
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                    color: const Color(0xFF3A2A1E), borderRadius: BorderRadius.circular(14)),
                child: Text(
                  status.seeDoctor
                      ? 'No period logged for over 3 months. Please check in with a doctor.'
                      : 'Your period seems late. Stress, travel and illness can shift it. '
                          'If it could be pregnancy or this keeps happening, talk to a doctor.',
                  style: const TextStyle(fontSize: 12, height: 1.45, color: Color(0xFFFFD3BA)),
                ),
              ),
            ],
          ],
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: FilledButton(
                  onPressed: _saving ? null : () => _logStart(DateTime.now()),
                  style: FilledButton.styleFrom(
                    backgroundColor: LyfeColors.pink,
                    foregroundColor: LyfeColors.bgDeep,
                    minimumSize: const Size.fromHeight(46),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                  ),
                  child: const Text('period started today', style: TextStyle(fontWeight: FontWeight.w700)),
                ),
              ),
              const SizedBox(width: 8),
              TextButton(
                onPressed: _saving ? null : _pickDate,
                child: const Text('other date', style: TextStyle(color: Color(0xFFFF9BCB))),
              ),
            ],
          ),
          const SizedBox(height: 4),
          const Text('Guidance only. Not a method of contraception.',
              style: TextStyle(fontSize: 11, color: LyfeColors.muted)),
        ],
      ),
    );
  }
}
