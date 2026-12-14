import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../app/theme.dart';
import '../../widgets/gradient_button.dart';
import '../../widgets/step_progress.dart';
import '../log/food.dart';
import 'quick_notes_repository.dart';

/// Screen 11 · Quick notes: capture now, AI tidies it, log later.
class QuickNotesScreen extends StatefulWidget {
  const QuickNotesScreen({super.key});

  @override
  State<QuickNotesScreen> createState() => _QuickNotesScreenState();
}

class _QuickNotesScreenState extends State<QuickNotesScreen> {
  final _repo = QuickNotesRepository();
  final _note = TextEditingController();
  List<QuickNote> _pending = [];
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _loadPending();
  }

  @override
  void dispose() {
    _note.dispose();
    super.dispose();
  }

  String _clean(Object e) => e.toString().replaceFirst('Exception: ', '');

  void _toast(String msg) =>
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));

  Future<void> _loadPending() async {
    try {
      final list = await _repo.pending();
      if (mounted) setState(() => _pending = list);
    } catch (_) {
      // keep the screen usable even if the list can't load
    }
  }

  Future<void> _saveForLater() async {
    final text = _note.text.trim();
    if (text.isEmpty) return _toast('Write a note first.');
    setState(() => _busy = true);
    try {
      await _repo.save(text);
      _note.clear();
      await _loadPending();
      _toast('Saved. Log it whenever you have a minute.');
    } catch (_) {
      _toast("Couldn't save. Check your internet.");
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _tidy(String text, {int? noteId}) async {
    if (text.trim().isEmpty) return _toast('Write a note first.');
    setState(() => _busy = true);
    try {
      final items = await _repo.tidy(text);
      if (!mounted) return;
      if (items.isEmpty) return _toast("Didn't find any food in that note.");
      final logged = await showModalBottomSheet<bool>(
        context: context,
        isScrollControlled: true,
        backgroundColor: LyfeColors.surface,
        shape: const RoundedRectangleBorder(
            borderRadius: BorderRadius.vertical(top: Radius.circular(28))),
        builder: (_) => _ReviewSheet(items: items, repo: _repo, noteId: noteId),
      );
      if (logged == true) {
        if (noteId == null) _note.clear();
        await _loadPending();
        _toast('Logged ✓ Check Today to see your ring.');
      }
    } catch (e) {
      _toast(_clean(e));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: ListView(
        padding: const EdgeInsets.fromLTRB(20, 14, 20, 24),
        children: [
          Row(
            children: [
              LyfeBackButton(onPressed: () => context.go('/log')),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('quick notes', style: lyfeDisplay(24)),
                    const Text('in a hurry? write it now, log it later',
                        style: TextStyle(fontSize: 12, color: LyfeColors.muted)),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 18),
          TextField(
            controller: _note,
            minLines: 3,
            maxLines: 6,
            maxLength: 1000,
            decoration: const InputDecoration(
              hintText: 'e.g. 2 roti n half plate chana at canteen + 1 doodh patti',
            ),
          ),
          const Text(
            'Tip: tap the mic on your phone keyboard to speak your note.',
            style: TextStyle(fontSize: 12, color: LyfeColors.muted),
          ),
          const SizedBox(height: 14),
          GradientButton(
            label: 'Tidy with AI & log',
            icon: Icons.auto_awesome,
            loading: _busy,
            onPressed: () => _tidy(_note.text),
          ),
          const SizedBox(height: 8),
          OutlinedButton(
            onPressed: _busy ? null : _saveForLater,
            style: OutlinedButton.styleFrom(
              minimumSize: const Size.fromHeight(52),
              foregroundColor: LyfeColors.text,
              side: const BorderSide(color: LyfeColors.border, width: 1.5),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
            ),
            child: const Text('Save for later'),
          ),
          if (_pending.isNotEmpty) ...[
            const SizedBox(height: 24),
            Text('waiting to log · ${_pending.length}',
                style: const TextStyle(
                    fontSize: 13, fontWeight: FontWeight.w700, color: LyfeColors.muted)),
            const SizedBox(height: 8),
            for (final n in _pending)
              Container(
                margin: const EdgeInsets.only(bottom: 8),
                padding: const EdgeInsets.fromLTRB(14, 10, 6, 10),
                decoration: BoxDecoration(
                    color: LyfeColors.surface, borderRadius: BorderRadius.circular(18)),
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(n.text, maxLines: 2, overflow: TextOverflow.ellipsis,
                              style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600)),
                          const SizedBox(height: 2),
                          Text(
                            '${n.createdAt.hour.toString().padLeft(2, '0')}:'
                            '${n.createdAt.minute.toString().padLeft(2, '0')}',
                            style: const TextStyle(fontSize: 11, color: LyfeColors.muted),
                          ),
                        ],
                      ),
                    ),
                    IconButton(
                      tooltip: 'Tidy and log',
                      onPressed: _busy ? null : () => _tidy(n.text, noteId: n.id),
                      icon: const Icon(Icons.auto_awesome, color: LyfeColors.lime),
                    ),
                    IconButton(
                      tooltip: 'Delete note',
                      onPressed: _busy
                          ? null
                          : () async {
                              await _repo.delete(n.id);
                              _loadPending();
                            },
                      icon: const Icon(Icons.delete_outline_rounded, color: LyfeColors.muted),
                    ),
                  ],
                ),
              ),
          ],
        ],
      ),
    );
  }
}

/// Check what the AI found, untick or fix calories, then log.
class _ReviewSheet extends StatefulWidget {
  const _ReviewSheet({required this.items, required this.repo, this.noteId});

  final List<ParsedItem> items;
  final QuickNotesRepository repo;
  final int? noteId;

  @override
  State<_ReviewSheet> createState() => _ReviewSheetState();
}

class _ReviewSheetState extends State<_ReviewSheet> {
  String _meal = mealForTime(DateTime.now());
  bool _saving = false;

  int get _count => widget.items.where((i) => i.selected).length;

  Future<void> _editKcal(ParsedItem item) async {
    final c = TextEditingController(text: item.kcal.round().toString());
    final value = await showDialog<double>(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: LyfeColors.surface,
        title: Text(item.name),
        content: TextField(
          controller: c,
          autofocus: true,
          keyboardType: TextInputType.number,
          decoration: const InputDecoration(labelText: 'kcal', suffixText: 'kcal'),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancel')),
          TextButton(
              onPressed: () => Navigator.pop(context, double.tryParse(c.text.trim())),
              child: const Text('Save')),
        ],
      ),
    );
    c.dispose();
    if (value != null && value >= 0) setState(() => item.kcal = value);
  }

  Future<void> _log() async {
    setState(() => _saving = true);
    try {
      await widget.repo.logItems(widget.items, meal: _meal, noteId: widget.noteId);
      if (mounted) Navigator.pop(context, true);
    } catch (_) {
      if (mounted) {
        setState(() => _saving = false);
        ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text("Couldn't log. Check your internet.")));
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: ConstrainedBox(
        constraints: BoxConstraints(maxHeight: MediaQuery.of(context).size.height * 0.85),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 20, 20, 16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text('AI tidied it up', style: lyfeDisplay(22)),
              const SizedBox(height: 4),
              const Text('Estimates only. Untick anything wrong, tap kcal to fix it.',
                  style: TextStyle(fontSize: 12, color: LyfeColors.muted)),
              const SizedBox(height: 12),
              Flexible(
                child: ListView(
                  shrinkWrap: true,
                  children: [
                    for (final item in widget.items)
                      CheckboxListTile(
                        value: item.selected,
                        onChanged: (v) => setState(() => item.selected = v ?? false),
                        contentPadding: EdgeInsets.zero,
                        controlAffinity: ListTileControlAffinity.leading,
                        activeColor: LyfeColors.violet,
                        title: Text(item.name, style: const TextStyle(fontWeight: FontWeight.w700)),
                        subtitle: Text(item.amount,
                            style: const TextStyle(color: LyfeColors.muted, fontSize: 12)),
                        secondary: TextButton(
                          onPressed: () => _editKcal(item),
                          child: Text('${item.kcal.round()} kcal',
                              style: const TextStyle(color: LyfeColors.lime, fontWeight: FontWeight.w700)),
                        ),
                      ),
                  ],
                ),
              ),
              const SizedBox(height: 10),
              Wrap(
                spacing: 6,
                children: [
                  for (final m in const ['breakfast', 'lunch', 'dinner', 'snack', 'suhoor', 'iftar'])
                    ChoiceChip(
                      label: Text(m),
                      selected: _meal == m,
                      onSelected: (_) => setState(() => _meal = m),
                      showCheckmark: false,
                      selectedColor: LyfeColors.violet,
                      backgroundColor: LyfeColors.field,
                      side: BorderSide.none,
                      shape: const StadiumBorder(),
                      visualDensity: VisualDensity.compact,
                      labelStyle: TextStyle(
                          fontSize: 12, color: _meal == m ? LyfeColors.bgDeep : LyfeColors.soft),
                    ),
                ],
              ),
              const SizedBox(height: 14),
              GradientButton(
                label: _count == 0 ? 'Nothing selected' : 'Log $_count to $_meal',
                loading: _saving,
                onPressed: _count == 0 ? null : _log,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
