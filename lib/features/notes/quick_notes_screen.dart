import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:image_picker/image_picker.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../app/theme.dart';
import '../../widgets/gradient_button.dart';
import '../../widgets/step_progress.dart';
import '../log/food.dart';
import '../nutrients/limit_check.dart';
import 'quick_notes_repository.dart';

/// Screen 11 · Log without weighing: a photo, a few words or a quick guess.
/// AI estimates it; you check and log (now or later).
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

  /// Taps like "shared with 1" add context the AI uses to scale portions.
  void _addHint(String hint) {
    final t = _note.text.trim();
    _note.text = t.isEmpty ? hint : '$t, $hint';
    _note.selection = TextSelection.collapsed(offset: _note.text.length);
  }

  Future<void> _photo() async {
    final source = await showModalBottomSheet<ImageSource>(
      context: context,
      backgroundColor: LyfeColors.surface,
      builder: (context) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(Icons.photo_camera_outlined),
              title: const Text('Take a photo of my meal'),
              onTap: () => Navigator.pop(context, ImageSource.camera),
            ),
            ListTile(
              leading: const Icon(Icons.photo_library_outlined),
              title: const Text('Choose from gallery'),
              onTap: () => Navigator.pop(context, ImageSource.gallery),
            ),
          ],
        ),
      ),
    );
    if (source == null) return;
    final photo = await ImagePicker().pickImage(source: source, maxWidth: 1600, imageQuality: 85);
    if (photo == null || !mounted) return;
    final bytes = await photo.readAsBytes();
    await _tidy(_note.text,
        imageBase64: base64Encode(bytes), mime: photo.mimeType ?? 'image/jpeg');
  }

  /// No AI, no weighing: a name and a rough calorie guess.
  Future<void> _quickGuess() async {
    final result = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      backgroundColor: LyfeColors.surface,
      shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(28))),
      builder: (_) => _GuessSheet(initialName: _note.text.trim()),
    );
    if (result == true && mounted) {
      _note.clear();
      _toast('Logged ✓');
      checkLimitsAfterLog(context);
    }
  }

  Future<void> _tidy(String text, {int? noteId, String? imageBase64, String? mime}) async {
    if (text.trim().isEmpty && imageBase64 == null) return _toast('Write a note or add a photo first.');
    setState(() => _busy = true);
    try {
      final items = await _repo.tidy(text, imageBase64: imageBase64, mime: mime);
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
        if (mounted) checkLimitsAfterLog(context);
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
                    Text('log without weighing', style: lyfeDisplay(24)),
                    const Text('ate out or no scale? photo, a few words, or a guess',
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
              hintText: 'e.g. 2 roti n half plate chana at canteen + 1 doodh patti\n'
                  'or: KFC zinger meal with fries and a regular Pepsi',
            ),
          ),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              for (final h in const [
                'ate all of it',
                'ate half',
                'shared with 1 person',
                'shared with 2 people',
                'small plate',
                'big plate',
                'from a restaurant',
                'no sugar in chai',
              ])
                ActionChip(
                  label: Text(h, style: const TextStyle(fontSize: 12)),
                  backgroundColor: LyfeColors.field,
                  side: BorderSide.none,
                  shape: const StadiumBorder(),
                  visualDensity: VisualDensity.compact,
                  onPressed: () => _addHint(h),
                ),
            ],
          ),
          const SizedBox(height: 6),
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
          Row(
            children: [
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: _busy ? null : _photo,
                  icon: const Icon(Icons.photo_camera_outlined, color: LyfeColors.lime),
                  label: const Text('photo of my meal'),
                  style: OutlinedButton.styleFrom(
                    minimumSize: const Size.fromHeight(52),
                    foregroundColor: LyfeColors.text,
                    side: const BorderSide(color: LyfeColors.border, width: 1.5),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: _busy ? null : _quickGuess,
                  icon: const Icon(Icons.bolt_rounded, color: LyfeColors.peach),
                  label: const Text('quick guess'),
                  style: OutlinedButton.styleFrom(
                    minimumSize: const Size.fromHeight(52),
                    foregroundColor: LyfeColors.text,
                    side: const BorderSide(color: LyfeColors.border, width: 1.5),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
          const Text('Photo: add a note too (e.g. "shared with 1") for a better estimate.',
              style: TextStyle(fontSize: 12, color: LyfeColors.muted)),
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

/// Quick guess: name + rough size or calories, no AI and no weighing.
class _GuessSheet extends StatefulWidget {
  const _GuessSheet({required this.initialName});
  final String initialName;

  @override
  State<_GuessSheet> createState() => _GuessSheetState();
}

class _GuessSheetState extends State<_GuessSheet> {
  late final _name = TextEditingController(text: widget.initialName);
  final _kcal = TextEditingController();
  String _tag = 'balanced';
  String _meal = mealForTime(DateTime.now());
  bool _saving = false;

  // Rough sizes when you have no idea of the calories.
  static const _sizes = [('light', 300), ('normal meal', 600), ('heavy meal', 900), ('feast / buffet', 1300)];

  @override
  void dispose() {
    _name.dispose();
    _kcal.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final kcal = double.tryParse(_kcal.text.trim());
    if (kcal == null || kcal <= 0 || kcal > 4000) {
      ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Pick a size or type calories (1 to 4000).')));
      return;
    }
    setState(() => _saving = true);
    try {
      await Supabase.instance.client.from('food_logs').insert({
        'food_id': 'guess',
        'name': '${_name.text.trim().isEmpty ? 'meal' : _name.text.trim()} (guess)',
        'servings': 1,
        'meal': _meal,
        'kcal': kcal,
        'tag': _tag,
      });
      if (mounted) Navigator.pop(context, true);
    } catch (_) {
      if (mounted) {
        setState(() => _saving = false);
        ScaffoldMessenger.of(context)
            .showSnackBar(const SnackBar(content: Text("Couldn't log. Check your internet.")));
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    ChoiceChip chip(String label, bool on, VoidCallback tap) => ChoiceChip(
          label: Text(label),
          selected: on,
          showCheckmark: false,
          selectedColor: LyfeColors.violet,
          backgroundColor: LyfeColors.field,
          side: BorderSide.none,
          shape: const StadiumBorder(),
          visualDensity: VisualDensity.compact,
          labelStyle: TextStyle(fontSize: 12, color: on ? LyfeColors.bgDeep : LyfeColors.soft),
          onSelected: (_) => tap(),
        );
    return Padding(
      padding: EdgeInsets.fromLTRB(20, 20, 20, 20 + MediaQuery.of(context).viewInsets.bottom),
      child: SingleChildScrollView(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text('quick guess', style: lyfeDisplay(22)),
            const SizedBox(height: 4),
            const Text('No scale, no photo? A rough guess still beats a blank day.',
                style: TextStyle(fontSize: 12, color: LyfeColors.muted)),
            const SizedBox(height: 12),
            TextField(controller: _name, decoration: const InputDecoration(labelText: 'what was it? (optional)')),
            const SizedBox(height: 12),
            const Text('how big?', style: TextStyle(fontWeight: FontWeight.w700)),
            const SizedBox(height: 6),
            Wrap(spacing: 6, runSpacing: 6, children: [
              for (final (label, kcal) in _sizes)
                chip('$label ≈$kcal', _kcal.text == '$kcal', () => setState(() => _kcal.text = '$kcal')),
            ]),
            const SizedBox(height: 8),
            TextField(
              controller: _kcal,
              keyboardType: TextInputType.number,
              onChanged: (_) => setState(() {}),
              decoration: const InputDecoration(labelText: 'or type calories', suffixText: 'kcal'),
            ),
            const SizedBox(height: 12),
            Wrap(spacing: 6, runSpacing: 6, children: [
              chip('everyday food', _tag == 'balanced', () => setState(() => _tag = 'balanced')),
              chip('treat', _tag == 'treat', () => setState(() => _tag = 'treat')),
            ]),
            const SizedBox(height: 8),
            Wrap(spacing: 6, runSpacing: 6, children: [
              for (final m in const ['breakfast', 'lunch', 'dinner', 'snack', 'suhoor', 'iftar'])
                chip(m, _meal == m, () => setState(() => _meal = m)),
            ]),
            const SizedBox(height: 16),
            GradientButton(label: 'log it', loading: _saving, onPressed: _save),
          ],
        ),
      ),
    );
  }
}
