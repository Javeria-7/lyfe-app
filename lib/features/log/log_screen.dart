import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';
import 'package:image_picker/image_picker.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../app/theme.dart';
import '../../widgets/gradient_button.dart';
import 'food.dart';
import 'log_repository.dart';
import '../nutrients/limit_check.dart';

/// Screen 9 Â· Add food: pick a meal, search, tap +, choose servings, done.
class LogScreen extends StatefulWidget {
  const LogScreen({super.key});

  @override
  State<LogScreen> createState() => _LogScreenState();
}

class _LogScreenState extends State<LogScreen> {
  final _repo = LogRepository();
  final _search = TextEditingController();
  Timer? _debounce;

  String _meal = mealForTime(DateTime.now());
  List<Food> _foods = [];
  bool _loading = true;
  String? _error;

  static const _meals = ['breakfast', 'lunch', 'dinner', 'snack', 'suhoor', 'iftar'];

  @override
  void initState() {
    super.initState();
    _runSearch();
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _search.dispose();
    super.dispose();
  }

  /// Wait until the user stops typing for 300 ms, then search.
  void _onTyped(String _) {
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 300), _runSearch);
  }

  Future<void> _runSearch() async {
    setState(() => _loading = true);
    try {
      final foods = await _repo.search(_search.text);
      if (mounted) setState(() {
        _foods = foods;
        _error = null;
      });
    } catch (_) {
      if (mounted) setState(() => _error = "Couldn't load foods. Check your internet.");
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _openFood(Food food) async {
    final logged = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      backgroundColor: LyfeColors.surface,
      shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(28))),
      builder: (_) => _ServingsSheet(food: food, meal: _meal, repo: _repo),
    );
    if (logged == true && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: Text('${food.name} added to $_meal âœ“'),
        action: SnackBarAction(label: 'See today', onPressed: () => context.go('/today')),
      ));
      checkLimitsAfterLog(context);
    }
  }

  Future<void> _createMyFood({Map<String, dynamic>? fromLabel}) async {
    final saved = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      backgroundColor: LyfeColors.surface,
      shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(28))),
      builder: (_) => _MyFoodSheet(repo: _repo, initial: fromLabel),
    );
    if (saved == true) _runSearch();
  }

  /// Photo of a nutrition label -> AI reads it -> pre-filled "my food" form.
  Future<void> _scanLabel() async {
    final source = await showModalBottomSheet<ImageSource>(
      context: context,
      backgroundColor: LyfeColors.surface,
      builder: (context) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(Icons.photo_camera_outlined),
              title: const Text('Take a photo of the label'),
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

    showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (_) => const Center(child: CircularProgressIndicator()),
    );
    Map<String, dynamic>? label;
    String? error;
    try {
      final bytes = await photo.readAsBytes();
      final res = await Supabase.instance.client.functions.invoke('scan-label', body: {
        'image_base64': base64Encode(bytes),
        'mime': photo.mimeType ?? 'image/jpeg',
      });
      label = ((res.data as Map)['label'] as Map).cast<String, dynamic>();
    } on FunctionException catch (e) {
      final d = e.details;
      error = d is Map && d['error'] is String ? d['error'] as String : "Couldn't read the label.";
    } catch (_) {
      error = "Couldn't read the label. Try again.";
    }
    if (!mounted) return;
    Navigator.of(context).pop(); // close the spinner
    if (error != null) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(error)));
      return;
    }
    await _createMyFood(fromLabel: label);
  }

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 16, 20, 0),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text("what's on your plate?", style: lyfeDisplay(26)),
                const SizedBox(height: 14),
                TextField(
                  controller: _search,
                  onChanged: _onTyped,
                  textInputAction: TextInputAction.search,
                  decoration: const InputDecoration(
                    hintText: 'search roti, daal, eggâ€¦',
                    prefixIcon: Icon(Icons.search_rounded, color: LyfeColors.muted),
                  ),
                ),
                const SizedBox(height: 12),
                SizedBox(
                  height: 40,
                  child: ListView.separated(
                    scrollDirection: Axis.horizontal,
                    itemCount: _meals.length,
                    separatorBuilder: (_, __) => const SizedBox(width: 8),
                    itemBuilder: (context, i) {
                      final m = _meals[i];
                      final on = m == _meal;
                      return ChoiceChip(
                        label: Text(m),
                        selected: on,
                        onSelected: (_) => setState(() => _meal = m),
                        showCheckmark: false,
                        selectedColor: LyfeColors.violet,
                        backgroundColor: LyfeColors.field,
                        side: BorderSide.none,
                        shape: const StadiumBorder(),
                        labelStyle: TextStyle(
                          color: on ? LyfeColors.bgDeep : LyfeColors.soft,
                          fontWeight: on ? FontWeight.w700 : FontWeight.w600,
                        ),
                      );
                    },
                  ),
                ),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 4,
                  children: [
                    TextButton.icon(
                      onPressed: () => context.go('/log/notes'),
                      icon: const Icon(Icons.photo_camera_outlined, color: LyfeColors.lime),
                      label: const Text('ate out? photo / describe / guess',
                          style: TextStyle(color: LyfeColors.lime, fontWeight: FontWeight.w700)),
                    ),
                    TextButton.icon(
                      onPressed: _scanLabel,
                      icon: const Icon(Icons.document_scanner_outlined, color: LyfeColors.lavender),
                      label: const Text('scan a label',
                          style: TextStyle(color: LyfeColors.lavender, fontWeight: FontWeight.w700)),
                    ),
                    TextButton.icon(
                      onPressed: _createMyFood,
                      icon: const Icon(Icons.add_rounded, color: LyfeColors.cyan),
                      label: const Text('create my food',
                          style: TextStyle(color: LyfeColors.cyan, fontWeight: FontWeight.w700)),
                    ),
                  ],
                ),
              ],
            ),
          ),
          Expanded(child: _buildList()),
        ],
      ),
    );
  }

  Widget _buildList() {
    if (_loading && _foods.isEmpty) {
      return const Center(child: CircularProgressIndicator());
    }
    if (_error != null) {
      return Center(child: Text(_error!, style: const TextStyle(color: LyfeColors.soft)));
    }
    if (_foods.isEmpty) {
      return const Center(
        child: Padding(
          padding: EdgeInsets.all(24),
          child: Text("Not found yet. Tap 'create my food' to add it once, then it's one tap.",
              textAlign: TextAlign.center, style: TextStyle(color: LyfeColors.soft)),
        ),
      );
    }
    return ListView.separated(
      padding: const EdgeInsets.fromLTRB(20, 4, 20, 24),
      itemCount: _foods.length,
      separatorBuilder: (_, __) => const SizedBox(height: 8),
      itemBuilder: (context, i) => _FoodTile(food: _foods[i], onTap: () => _openFood(_foods[i])),
    );
  }
}

class _FoodTile extends StatelessWidget {
  const _FoodTile({required this.food, required this.onTap});

  final Food food;
  final VoidCallback onTap;

  static (Color, Color) tagColors(String? tag) => switch (tag) {
        'treat' => (const Color(0xFF2A2119), const Color(0xFFFFC7A8)),
        'balanced' => (const Color(0xFF231D35), LyfeColors.lavender),
        _ => (const Color(0xFF172621), const Color(0xFF9DF0D2)),
      };

  @override
  Widget build(BuildContext context) {
    final (bg, fg) = tagColors(food.tag);
    return Material(
      color: LyfeColors.surface,
      borderRadius: BorderRadius.circular(18),
      child: InkWell(
        borderRadius: BorderRadius.circular(18),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 10, 12),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(food.name, style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700)),
                    const SizedBox(height: 2),
                    Text('${food.servingName} Â· ${food.kcal.round()} kcal${food.isMine ? ' Â· mine' : ''}',
                        style: const TextStyle(fontSize: 12, color: LyfeColors.muted)),
                  ],
                ),
              ),
              if (food.tag != null)
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
                  decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(99)),
                  child: Text(food.tag!,
                      style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: fg)),
                ),
              const SizedBox(width: 8),
              const Icon(Icons.add_circle_rounded, color: LyfeColors.lime, semanticLabel: 'Add'),
            ],
          ),
        ),
      ),
    );
  }
}

/// Bottom sheet: choose how many servings, see the numbers, add.
class _ServingsSheet extends StatefulWidget {
  const _ServingsSheet({required this.food, required this.meal, required this.repo});

  final Food food;
  final String meal;
  final LogRepository repo;

  @override
  State<_ServingsSheet> createState() => _ServingsSheetState();
}

class _ServingsSheetState extends State<_ServingsSheet> {
  double _servings = 1;
  // Drinks are logged in ml (for water-like drinks 1 ml â‰ˆ 1 g).
  late final bool _isDrink = RegExp(r'glass|can|bottle|\bml\b|drink|chai|tea|coffee|lassi|juice',
          caseSensitive: false)
      .hasMatch('${widget.food.servingName} ${widget.food.name}');
  bool _saving = false;
  bool _byGrams = false;
  late final _grams = TextEditingController(
      text: widget.food.servingG?.round().toString() ?? '');

  @override
  void dispose() {
    _grams.dispose();
    super.dispose();
  }

  /// Typing grams works out the servings for us.
  void _onGrams(String v) {
    final g = double.tryParse(v.trim());
    final per = widget.food.servingG;
    if (g == null || per == null || per <= 0) return;
    setState(() => _servings = (g / per).clamp(0.05, 30.0).toDouble());
  }

  Future<void> _add() async {
    setState(() => _saving = true);
    try {
      await widget.repo.log(widget.food, servings: _servings, meal: widget.meal);
      if (mounted) Navigator.pop(context, true);
    } catch (_) {
      if (mounted) {
        setState(() => _saving = false);
        ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text("Couldn't save. Check your internet and try again.")));
      }
    }
  }

  String get _amount => _servings == _servings.roundToDouble()
      ? _servings.toInt().toString()
      : _servings.toStringAsFixed(1);

  @override
  Widget build(BuildContext context) {
    final f = widget.food;
    Widget stat(String label, double v, String unit) => Expanded(
          child: Column(
            children: [
              Text('${v.round()}$unit', style: lyfeDisplay(20)),
              Text(label, style: const TextStyle(fontSize: 12, color: LyfeColors.muted)),
            ],
          ),
        );

    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.of(context).viewInsets.bottom),
      child: SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(22, 22, 22, 18),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(f.name, style: lyfeDisplay(22)),
            const SizedBox(height: 4),
            Text('${f.servingName} per serving',
                style: const TextStyle(color: LyfeColors.muted)),
            const SizedBox(height: 18),
            if (f.servingG != null) ...[
              SegmentedButton<bool>(
                segments: [
                  const ButtonSegment(value: false, label: Text('servings')),
                  ButtonSegment(value: true, label: Text(_isDrink ? 'ml' : 'grams')),
                ],
                selected: {_byGrams},
                showSelectedIcon: false,
                onSelectionChanged: (s) => setState(() {
                  _byGrams = s.first;
                  if (_byGrams) {
                    _grams.text = (f.servingG! * _servings).round().toString();
                  }
                }),
              ),
              const SizedBox(height: 16),
            ],
            if (_byGrams)
              TextField(
                controller: _grams,
                autofocus: true,
                keyboardType: const TextInputType.numberWithOptions(decimal: true),
                inputFormatters: [FilteringTextInputFormatter.allow(RegExp(r'[0-9.]'))],
                onChanged: _onGrams,
                textAlign: TextAlign.center,
                style: lyfeDisplay(24),
                decoration: InputDecoration(
                    labelText: _isDrink ? 'how many ml?' : 'how many grams?',
                    suffixText: _isDrink ? 'ml' : 'g'),
              )
            else
              Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                IconButton.filledTonal(
                  tooltip: 'Less',
                  onPressed: _servings > 0.5 ? () => setState(() => _servings -= 0.5) : null,
                  icon: const Icon(Icons.remove_rounded),
                ),
                const SizedBox(width: 18),
                Text('$_amount Ã— ${f.servingName}', style: lyfeDisplay(20)),
                const SizedBox(width: 18),
                IconButton.filledTonal(
                  tooltip: 'More',
                  onPressed: _servings < 10 ? () => setState(() => _servings += 0.5) : null,
                  icon: const Icon(Icons.add_rounded),
                ),
              ],
            ),
            const SizedBox(height: 18),
            Row(
              children: [
                stat('kcal', f.kcal * _servings, ''),
                stat('protein', f.proteinG * _servings, ' g'),
                stat('carbs', f.carbsG * _servings, ' g'),
                stat('fat', f.fatG * _servings, ' g'),
              ],
            ),
            const SizedBox(height: 22),
            GradientButton(label: 'Add to ${widget.meal}', loading: _saving, onPressed: _add),
          ],
        ),
      ),
      ),
    );
  }
}

/// Bottom sheet: save a food once (e.g. from a snack's label).
class _MyFoodSheet extends StatefulWidget {
  const _MyFoodSheet({required this.repo, this.initial});

  final LogRepository repo;
  final Map<String, dynamic>? initial; // values read from a label photo

  @override
  State<_MyFoodSheet> createState() => _MyFoodSheetState();
}

class _MyFoodSheetState extends State<_MyFoodSheet> {
  final _form = GlobalKey<FormState>();
  final _name = TextEditingController();
  final _serving = TextEditingController(text: '1 pack');
  final _servingG = TextEditingController();
  final _kcal = TextEditingController();
  final _protein = TextEditingController();
  final _carbs = TextEditingController();
  final _fat = TextEditingController();
  final _sodium = TextEditingController();
  final _sugar = TextEditingController();
  final _fiber = TextEditingController();
  final _satFat = TextEditingController();
  final _caffeine = TextEditingController();
  String _tag = 'treat';
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    final l = widget.initial;
    if (l == null) return;
    String n(String k) {
      final v = l[k];
      return v is num ? (v == v.roundToDouble() ? v.toInt().toString() : v.toStringAsFixed(1)) : '';
    }
    _name.text = (l['name'] as String?) ?? '';
    _serving.text = (l['serving_name'] as String?) ?? '1 serving';
    _servingG.text = n('serving_g');
    _kcal.text = n('kcal');
    _protein.text = n('protein_g');
    _carbs.text = n('carbs_g');
    _fat.text = n('fat_g');
    _sodium.text = n('sodium_mg');
    _sugar.text = n('sugar_g');
    _fiber.text = n('fiber_g');
    _satFat.text = n('sat_fat_g');
    _caffeine.text = n('caffeine_mg');
  }

  @override
  void dispose() {
    for (final c in [_name, _serving, _servingG, _kcal, _protein, _carbs, _fat, _sodium,
        _sugar, _fiber, _satFat, _caffeine]) {
      c.dispose();
    }
    super.dispose();
  }

  double? _num(TextEditingController c) => double.tryParse(c.text.trim());

  /// e.g. "contains sucralose Â· caffeine 32 mg Â· sugar 12 g"
  String _labelFlags() {
    final l = widget.initial ?? const {};
    final parts = <String>[
      if (l['sweeteners'] is List && (l['sweeteners'] as List).isNotEmpty)
        'contains ${(l['sweeteners'] as List).join(', ')}',
      if (l['caffeine_mg'] is num) 'caffeine ${(l['caffeine_mg'] as num).round()} mg',
      if (l['sugar_g'] is num) 'sugar ${(l['sugar_g'] as num).round()} g',
    ];
    return parts.join(' Â· ');
  }

  Future<void> _save() async {
    if (!_form.currentState!.validate()) return;
    setState(() => _saving = true);
    try {
      await widget.repo.saveMyFood(
        name: _name.text.trim(),
        servingName: _serving.text.trim().isEmpty ? '1 serving' : _serving.text.trim(),
        kcal: _num(_kcal)!,
        servingG: _num(_servingG),
        proteinG: _num(_protein),
        carbsG: _num(_carbs),
        fatG: _num(_fat),
        sodiumMg: _num(_sodium),
        tag: _tag,
        extras: {
          'sugar_g': _num(_sugar),
          'fiber_g': _num(_fiber),
          'sat_fat_g': _num(_satFat),
          'caffeine_mg': _num(_caffeine),
        },
      );
      if (mounted) Navigator.pop(context, true);
    } catch (_) {
      if (mounted) {
        setState(() => _saving = false);
        ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text("Couldn't save. Check your internet and try again.")));
      }
    }
  }

  Widget _numField(String label, TextEditingController c, {bool required = false}) => Expanded(
        child: TextFormField(
          controller: c,
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          inputFormatters: [FilteringTextInputFormatter.allow(RegExp(r'[0-9.]'))],
          decoration: InputDecoration(labelText: label),
          validator: required
              ? (v) => double.tryParse(v?.trim() ?? '') == null ? 'needed' : null
              : null,
        ),
      );

  @override
  Widget build(BuildContext context) {
    return Padding(
      // keeps the form above the keyboard
      padding: EdgeInsets.only(bottom: MediaQuery.of(context).viewInsets.bottom),
      child: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(22, 22, 22, 18),
          child: Form(
            key: _form,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(widget.initial == null ? 'create my food' : 'label read âœ“', style: lyfeDisplay(22)),
                const SizedBox(height: 4),
                Text(
                  widget.initial == null
                      ? 'Copy the numbers from the label, for ONE serving.'
                      : 'AI read this label. Check every number before saving.',
                  style: const TextStyle(color: LyfeColors.muted),
                ),
                if (widget.initial != null && _labelFlags().isNotEmpty) ...[
                  const SizedBox(height: 8),
                  Text(_labelFlags(), style: const TextStyle(color: LyfeColors.lavender, fontSize: 13)),
                ],
                const SizedBox(height: 16),
                TextFormField(
                  controller: _name,
                  decoration: const InputDecoration(labelText: 'name (e.g. masala noodles)'),
                  validator: (v) => (v ?? '').trim().isEmpty ? 'Give it a name' : null,
                ),
                const SizedBox(height: 10),
                Row(children: [
                  Expanded(
                    flex: 3,
                    child: TextFormField(
                      controller: _serving,
                      decoration: const InputDecoration(labelText: 'one serving isâ€¦ (1 pack)'),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    flex: 2,
                    child: TextFormField(
                      controller: _servingG,
                      keyboardType: const TextInputType.numberWithOptions(decimal: true),
                      inputFormatters: [FilteringTextInputFormatter.allow(RegExp(r'[0-9.]'))],
                      decoration: const InputDecoration(labelText: 'grams (optional)'),
                    ),
                  ),
                ]),
                const SizedBox(height: 10),
                Row(children: [
                  _numField('kcal', _kcal, required: true),
                  const SizedBox(width: 10),
                  _numField('sodium mg', _sodium),
                ]),
                const SizedBox(height: 10),
                Row(children: [
                  _numField('protein g', _protein),
                  const SizedBox(width: 10),
                  _numField('carbs g', _carbs),
                  const SizedBox(width: 10),
                  _numField('fat g', _fat),
                ]),
                const SizedBox(height: 10),
                Row(children: [
                  _numField('sugar g', _sugar),
                  const SizedBox(width: 10),
                  _numField('fiber g', _fiber),
                ]),
                const SizedBox(height: 10),
                Row(children: [
                  _numField('sat. fat g', _satFat),
                  const SizedBox(width: 10),
                  _numField('caffeine mg', _caffeine),
                ]),
                const SizedBox(height: 14),
                SegmentedButton<String>(
                  segments: const [
                    ButtonSegment(value: 'nourishing', label: Text('nourishing')),
                    ButtonSegment(value: 'balanced', label: Text('balanced')),
                    ButtonSegment(value: 'treat', label: Text('treat')),
                  ],
                  selected: {_tag},
                  onSelectionChanged: (s) => setState(() => _tag = s.first),
                  showSelectedIcon: false,
                ),
                const SizedBox(height: 20),
                GradientButton(label: 'Save to my foods', loading: _saving, onPressed: _save),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

