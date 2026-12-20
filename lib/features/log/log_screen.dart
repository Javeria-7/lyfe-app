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

/// Screen 9 · Add food: pick a meal, search, tap +, choose servings, done.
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
  List<Food> _online = []; // USDA / Open Food Facts results
  bool _onlineLoading = false;
  String? _onlineNote;
  List<Food> _usuals = [];
  bool _loading = true;
  String? _error;

  static const _meals = ['breakfast', 'lunch', 'dinner', 'snack', 'suhoor', 'iftar'];

  @override
  void initState() {
    super.initState();
    _runSearch();
    _loadUsuals();
  }

  Future<void> _loadUsuals() async {
    try {
      final u = await _repo.usuals();
      if (mounted) setState(() => _usuals = u);
    } catch (_) {
      // usuals are a shortcut; the list still works without them
    }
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
    final q = _search.text.trim();
    setState(() {
      _loading = true;
      _online = [];
      _onlineNote = null;
    });
    // all digits = a barcode typed in
    if (RegExp(r'^\d{8,14}$').hasMatch(q)) {
      setState(() {
        _foods = [];
        _loading = false;
      });
      return _searchBarcode(q);
    }
    try {
      final foods = await _repo.search(q);
      if (!mounted || _search.text.trim() != q) return;
      setState(() {
        _foods = foods;
        _error = null;
      });
      // not much in our list -> ask USDA too
      if (q.length >= 3 && foods.length < 5) _searchOnline(q);
    } catch (_) {
      if (mounted) setState(() => _error = "Couldn't load foods. Check your internet.");
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _searchOnline(String q) async {
    setState(() => _onlineLoading = true);
    try {
      final found = await _repo.searchOnline(q);
      if (!mounted || _search.text.trim() != q) return;
      setState(() {
        _online = found;
        _onlineNote = found.isEmpty ? 'Nothing in USDA either. Try another word, or add your own food.' : null;
      });
    } catch (_) {
      if (mounted) setState(() => _onlineNote = 'Online search is unavailable right now.');
    } finally {
      if (mounted) setState(() => _onlineLoading = false);
    }
  }

  Future<void> _searchBarcode(String code) async {
    setState(() => _onlineLoading = true);
    try {
      final food = await _repo.lookupBarcode(code);
      if (!mounted) return;
      setState(() {
        _online = food == null ? [] : [food];
        _onlineNote = food == null
            ? 'This barcode isn’t in Open Food Facts yet. Scan the label instead.'
            : null;
      });
    } catch (_) {
      if (mounted) setState(() => _onlineNote = 'Barcode lookup is unavailable right now.');
    } finally {
      if (mounted) setState(() => _onlineLoading = false);
    }
  }

  /// Save a USDA / Open Food Facts food to "my foods" so it's one tap next time.
  Future<void> _saveOnlineToMine(Food f) => _myFoodSheet(initial: {
        'name': f.name,
        'serving_name': f.servingName,
        'serving_g': f.servingG,
        'kcal': f.kcal,
        'protein_g': f.proteinG,
        'carbs_g': f.carbsG,
        'fat_g': f.fatG,
        'sodium_mg': f.sodiumMg,
        'servings_per_pack': f.servingsPerPack,
        'barcode': f.id.startsWith('off:') ? f.id.substring(4) : null,
        ...f.micros,
        '_from': f.sourceBadge,
      });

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
        content: Text('${food.name} added to $_meal ✓'),
        action: SnackBarAction(label: 'See today', onPressed: () => context.go('/today')),
      ));
      checkLimitsAfterLog(context);
      _loadUsuals();
    }
  }

  Future<void> _createMyFood({Map<String, dynamic>? fromLabel}) => _myFoodSheet(initial: fromLabel);

  /// Edit or delete one of your own foods.
  Future<void> _editMyFood(Food f) => _myFoodSheet(
        editId: int.tryParse(f.id.replaceFirst('my:', '')),
        initial: {
          'name': f.name,
          'serving_name': f.servingName,
          'serving_g': f.servingG,
          'kcal': f.kcal,
          'protein_g': f.proteinG,
          'carbs_g': f.carbsG,
          'fat_g': f.fatG,
          'sodium_mg': f.sodiumMg,
          'tag': f.tag,
          'pieces_per_serving': f.piecesPerServing,
          'servings_per_pack': f.servingsPerPack,
          'is_daily': f.isDaily,
          ...f.micros,
        },
      );

  Future<void> _myFoodSheet({Map<String, dynamic>? initial, int? editId}) async {
    final result = await showModalBottomSheet<_MyFoodResult>(
      context: context,
      isScrollControlled: true,
      backgroundColor: LyfeColors.surface,
      shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(28))),
      builder: (_) => _MyFoodSheet(repo: _repo, initial: initial, editId: editId),
    );
    if (result == null) return;
    await _runSearch();
    _loadUsuals();
    if (!mounted) return;
    if (result.deleted) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Deleted from my foods.')));
    } else if (result.logNow && result.food != null) {
      await _openFood(result.food!);
    } else {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: Text('${result.food?.name ?? 'Food'} saved to my foods ✓ Search it any time.')));
    }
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
      // AI saw a barcode? Ask Open Food Facts too, so the user can compare.
      final code = (label['barcode'] as String?)?.replaceAll(RegExp(r'\D'), '');
      if (code != null && code.length >= 8) {
        try {
          final off = await _repo.lookupBarcode(code);
          if (off != null) label['_off_kcal_serving'] = off.kcal * ((label['serving_g'] as num?)?.toDouble() ?? 100) / (off.servingG ?? 100);
        } catch (_) {}
      }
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
                    hintText: 'search roti, daal, egg…',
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
                      label: const Text('add my own food',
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
    if (_loading && _foods.isEmpty && _online.isEmpty) {
      return const Center(child: CircularProgressIndicator());
    }
    if (_error != null) {
      return Center(child: Text(_error!, style: const TextStyle(color: LyfeColors.soft)));
    }
    final searching = _search.text.trim().isNotEmpty;
    Widget header(String text) => Padding(
          padding: const EdgeInsets.only(top: 6, bottom: 8),
          child: Text(text, style: const TextStyle(fontSize: 12, color: LyfeColors.muted, fontWeight: FontWeight.w700)),
        );
    Widget tile(Food f) => Padding(
          padding: const EdgeInsets.only(bottom: 8),
          child: _FoodTile(
            food: f,
            onTap: () => _openFood(f),
            onEdit: f.isMine ? () => _editMyFood(f) : null,
            onSave: f.sourceBadge != null ? () => _saveOnlineToMine(f) : null,
          ),
        );

    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 4, 20, 24),
      children: [
        // ---- your usuals: one tap for daily products ----
        if (!searching && _usuals.isNotEmpty) ...[
          header('⭐ your usuals'),
          SizedBox(
            height: 40,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              itemCount: _usuals.length,
              separatorBuilder: (_, _) => const SizedBox(width: 8),
              itemBuilder: (_, i) {
                final f = _usuals[i];
                return ActionChip(
                  avatar: Icon(f.isDaily ? Icons.star_rounded : Icons.history_rounded,
                      size: 16, color: f.isDaily ? LyfeColors.lime : LyfeColors.muted),
                  label: Text(f.name, overflow: TextOverflow.ellipsis),
                  backgroundColor: LyfeColors.field,
                  side: BorderSide.none,
                  shape: const StadiumBorder(),
                  onPressed: () => _openFood(f),
                );
              },
            ),
          ),
          const SizedBox(height: 12),
        ],
        if (_foods.isEmpty && !_onlineLoading && _online.isEmpty)
          Padding(
            padding: const EdgeInsets.all(24),
            child: Text(
              _onlineNote ?? "Not found yet. Tap 'add my own food': add it once, then it's one tap.",
              textAlign: TextAlign.center,
              style: const TextStyle(color: LyfeColors.soft),
            ),
          ),
        for (final f in _foods) tile(f),
        // ---- trusted online databases ----
        if (_onlineLoading)
          const Padding(
            padding: EdgeInsets.all(16),
            child: Center(child: SizedBox(width: 22, height: 22, child: CircularProgressIndicator(strokeWidth: 2))),
          ),
        if (_online.isNotEmpty) ...[
          header(_online.first.source == 'off'
              ? '📦 from Open Food Facts (check the numbers)'
              : '🔎 more from USDA FoodData Central'),
          for (final f in _online) tile(f),
        ],
        if (_onlineNote != null && _foods.isNotEmpty)
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: Text(_onlineNote!, style: const TextStyle(fontSize: 12, color: LyfeColors.muted)),
          ),
        if (searching)
          const Padding(
            padding: EdgeInsets.only(top: 12),
            child: Text(
              'Tip: type a barcode number to look up a packet. '
              'Online data: USDA FoodData Central · Open Food Facts (ODbL).',
              style: TextStyle(fontSize: 11, color: LyfeColors.muted),
            ),
          ),
      ],
    );
  }
}

class _FoodTile extends StatelessWidget {
  const _FoodTile({required this.food, required this.onTap, this.onEdit, this.onSave});

  final Food food;
  final VoidCallback onTap;
  final VoidCallback? onEdit; // only for "my foods"
  final VoidCallback? onSave; // online foods: save to my foods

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
        onLongPress: onEdit,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 10, 12),
          child: Row(
            children: [
              if (onSave != null)
                IconButton(
                  tooltip: 'save to my foods',
                  visualDensity: VisualDensity.compact,
                  onPressed: onSave,
                  icon: const Icon(Icons.bookmark_add_outlined, size: 20, color: LyfeColors.lime),
                ),
              if (onEdit != null)
                IconButton(
                  tooltip: 'edit my food',
                  visualDensity: VisualDensity.compact,
                  onPressed: onEdit,
                  icon: const Icon(Icons.edit_outlined, size: 18, color: LyfeColors.muted),
                ),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(food.name, style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700)),
                    const SizedBox(height: 2),
                    Text(
                        '${food.servingName} · ${food.kcal.round()} kcal'
                        '${food.isMine ? (food.isDaily ? ' · ⭐ mine' : ' · mine') : ''}'
                        '${food.sourceBadge != null ? ' · ${food.sourceBadge}' : ''}',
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
  // Drinks are logged in ml (for water-like drinks 1 ml ≈ 1 g).
  late final bool _isDrink = RegExp(r'glass|can|bottle|\bml\b|drink|chai|tea|coffee|lassi|juice',
          caseSensitive: false)
      .hasMatch('${widget.food.servingName} ${widget.food.name}');
  bool _saving = false;
  static bool _preferGrams = false; // remembers what you used last time
  double _share = 1; // shared plate: my part of it (1, 1/2, 1/3, 1/4)
  bool _spoonsStarted = false; // first spoon tap starts from 0 g
  late bool _byGrams = _preferGrams && widget.food.servingG != null;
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
      await widget.repo.log(widget.food, servings: _servings * _share, meal: widget.meal);
      if (mounted) Navigator.pop(context, true);
    } catch (_) {
      if (mounted) {
        setState(() => _saving = false);
        ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text("Couldn't save. Check your internet and try again.")));
      }
    }
  }

  /// +/− moves one piece at a time for biscuits etc., else half a serving.
  double get _step => widget.food.piecesPerServing != null ? 1 / widget.food.piecesPerServing! : 0.5;

  static String _fmtNum(double v) =>
      v == v.roundToDouble() ? v.toInt().toString() : v.toStringAsFixed(1);

  Widget _quick(String label, double servings) => ChoiceChip(
        label: Text(label),
        selected: !_byGrams && (_servings - servings).abs() < 0.01,
        showCheckmark: false,
        selectedColor: LyfeColors.violet,
        backgroundColor: LyfeColors.field,
        side: BorderSide.none,
        shape: const StadiumBorder(),
        onSelected: (_) => setState(() {
          _byGrams = false;
          _servings = (servings * 100).round() / 100;
        }),
      );

  String get _amount => _servings == _servings.roundToDouble()
      ? _servings.toInt().toString()
      : _servings.toStringAsFixed(2).replaceFirst(RegExp(r'0$'), '');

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
            Text(
              '${f.servingName} per serving'
              '${f.piecesPerServing != null ? ' · ${_fmtNum(f.piecesPerServing!)} pieces' : ''}'
              '${f.servingsPerPack != null ? ' · ${_fmtNum(f.servingsPerPack!)} servings in the pack' : ''}',
              style: const TextStyle(color: LyfeColors.muted),
            ),
            if (f.sourceBadge != null)
              Text('data: ${f.sourceBadge}', style: const TextStyle(fontSize: 11, color: LyfeColors.muted)),
            const SizedBox(height: 14),
            // biscuits, rusks, slices: count pieces or the whole pack
            if (f.piecesPerServing != null || f.servingsPerPack != null) ...[
              Wrap(
                spacing: 6,
                runSpacing: 6,
                alignment: WrapAlignment.center,
                children: [
                  if (f.piecesPerServing != null)
                    for (final n in const [1, 2, 3, 4, 6])
                      _quick('$n piece${n == 1 ? '' : 's'}', n / f.piecesPerServing!),
                  if (f.servingsPerPack != null) ...[
                    _quick('half pack', f.servingsPerPack! / 2),
                    _quick('whole pack', f.servingsPerPack!),
                  ],
                ],
              ),
              const SizedBox(height: 14),
            ],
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
                  _preferGrams = s.first;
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
              ),
            if (_byGrams) ...[
              const SizedBox(height: 10),
              // no scale? count spoons (rice, dessert, halwa, sugar…)
              Wrap(
                spacing: 6,
                runSpacing: 6,
                alignment: WrapAlignment.center,
                children: [
                  for (final (label, g) in const [
                    ('+1 tsp ≈5', 5.0),
                    ('+1 tbsp ≈15', 15.0),
                    ('+1 serving spoon ≈50', 50.0),
                  ])
                    ActionChip(
                      label: Text('$label ${_isDrink ? 'ml' : 'g'}', style: const TextStyle(fontSize: 12)),
                      backgroundColor: LyfeColors.field,
                      side: BorderSide.none,
                      shape: const StadiumBorder(),
                      onPressed: () {
                        final now = double.tryParse(_grams.text.trim()) ?? 0;
                        final next = (_spoonsStarted ? now : 0) + g;
                        _spoonsStarted = true;
                        _grams.text = next.round().toString();
                        _onGrams(_grams.text);
                      },
                    ),
                  if (_spoonsStarted)
                    TextButton(
                      onPressed: () => setState(() {
                        _spoonsStarted = false;
                        _grams.clear();
                      }),
                      child: const Text('clear'),
                    ),
                ],
              ),
              const Text('Spoons are a close estimate (level spoon). Heaped spoons ≈ 1.5×.',
                  textAlign: TextAlign.center, style: TextStyle(fontSize: 11, color: LyfeColors.muted)),
            ]
            else
              Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                IconButton.filledTonal(
                  tooltip: 'Less',
                  onPressed: _servings > _step + 0.001 ? () => setState(() => _servings -= _step) : null,
                  icon: const Icon(Icons.remove_rounded),
                ),
                const SizedBox(width: 18),
                Column(children: [
                  Text('$_amount × ${f.servingName}', style: lyfeDisplay(20)),
                  if (f.piecesPerServing != null)
                    Text('= ${_fmtNum(_servings * f.piecesPerServing!)} pieces',
                        style: const TextStyle(fontSize: 12, color: LyfeColors.muted)),
                  if (f.servingG != null)
                    Text('≈ ${(f.servingG! * _servings).round()} ${_isDrink ? 'ml' : 'g'}',
                        style: const TextStyle(fontSize: 12, color: LyfeColors.muted)),
                ]),
                const SizedBox(width: 18),
                IconButton.filledTonal(
                  tooltip: 'More',
                  onPressed: _servings < 30 ? () => setState(() => _servings += _step) : null,
                  icon: const Icon(Icons.add_rounded),
                ),
              ],
            ),
            const SizedBox(height: 12),
            // eating from a shared plate / sharing a dessert
            Wrap(
              spacing: 6,
              alignment: WrapAlignment.center,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                const Text('my share:', style: TextStyle(fontSize: 12, color: LyfeColors.muted)),
                for (final (label, v) in const [('all', 1.0), ('½', 0.5), ('⅓', 1 / 3), ('¼', 0.25)])
                  ChoiceChip(
                    label: Text(label),
                    selected: (_share - v).abs() < 0.001,
                    showCheckmark: false,
                    selectedColor: LyfeColors.violet,
                    backgroundColor: LyfeColors.field,
                    side: BorderSide.none,
                    shape: const StadiumBorder(),
                    visualDensity: VisualDensity.compact,
                    onSelected: (_) => setState(() => _share = v),
                  ),
              ],
            ),
            if (f.servingG == null)
              const Padding(
                padding: EdgeInsets.only(top: 10),
                child: Text(
                  'No weight saved for this food, so servings are a close estimate. '
                  'Add grams to it (✏️ in my foods) to log by weight next time.',
                  textAlign: TextAlign.center,
                  style: TextStyle(fontSize: 11, color: LyfeColors.muted),
                ),
              ),
            const SizedBox(height: 18),
            Row(
              children: [
                stat('kcal', f.kcal * _servings * _share, ''),
                stat('protein', f.proteinG * _servings * _share, ' g'),
                stat('carbs', f.carbsG * _servings * _share, ' g'),
                stat('fat', f.fatG * _servings * _share, ' g'),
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
class _MyFoodResult {
  const _MyFoodResult({this.food, this.logNow = false, this.deleted = false});
  final Food? food;
  final bool logNow;
  final bool deleted;
}

class _MyFoodSheet extends StatefulWidget {
  const _MyFoodSheet({required this.repo, this.initial, this.editId});

  final LogRepository repo;
  final Map<String, dynamic>? initial; // from a label photo, or the food being edited
  final int? editId; // set when editing an existing "my food"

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
  final _piecesServing = TextEditingController(); // biscuits in one serving
  final _piecesPack = TextEditingController(); // biscuits in the whole pack
  final _packG = TextEditingController(); // whole pack weight
  double? _servingsPerPack; // when known directly (label / Open Food Facts)
  String? _barcode;
  bool _isDaily = false;
  String _tag = 'treat';
  bool _saving = false;
  bool _logNow = false; // "save and log it now"

  bool get _editing => widget.editId != null;

  @override
  void initState() {
    super.initState();
    final l = widget.initial;
    if (l == null) return;
    if (l['tag'] is String) {
      _tag = l['tag'] as String;
    } else if (l['_from'] != null) {
      _tag = 'balanced'; // plain foods from USDA aren't treats by default
    }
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
    _piecesServing.text = n('pieces_per_serving');
    _packG.text = n('pack_weight_g');
    _servingsPerPack = (l['servings_per_pack'] as num?)?.toDouble();
    final pps = (l['pieces_per_serving'] as num?)?.toDouble();
    if (l['pieces_per_pack'] is num) {
      _piecesPack.text = n('pieces_per_pack');
    } else if (pps != null && _servingsPerPack != null) {
      final total = pps * _servingsPerPack!;
      _piecesPack.text = total == total.roundToDouble() ? total.toInt().toString() : total.toStringAsFixed(1);
    }
    _barcode = l['barcode'] as String?;
    _isDaily = l['is_daily'] as bool? ?? false;
  }

  @override
  void dispose() {
    for (final c in [_name, _serving, _servingG, _kcal, _protein, _carbs, _fat, _sodium,
        _sugar, _fiber, _satFat, _caffeine, _piecesServing, _piecesPack, _packG]) {
      c.dispose();
    }
    super.dispose();
  }

  double? _num(TextEditingController c) => double.tryParse(c.text.trim());

  /// e.g. "contains sucralose · caffeine 32 mg · sugar 12 g"
  String _labelFlags() {
    final l = widget.initial ?? const {};
    final parts = <String>[
      if (l['_from'] is String) 'numbers from ${l['_from']}',
      if (l['_off_kcal_serving'] is num)
        'Open Food Facts says ≈${(l['_off_kcal_serving'] as num).round()} kcal for this serving',
      if (l['sweeteners'] is List && (l['sweeteners'] as List).isNotEmpty)
        'contains ${(l['sweeteners'] as List).join(', ')}',
      if (l['caffeine_mg'] is num) 'caffeine ${(l['caffeine_mg'] as num).round()} mg',
      if (l['sugar_g'] is num) 'sugar ${(l['sugar_g'] as num).round()} g',
    ];
    return parts.join(' · ');
  }

  Future<void> _save() async {
    if (!_form.currentState!.validate()) return;
    setState(() => _saving = true);
    try {
      final pack = packInfo(
        servingG: _num(_servingG),
        piecesPerServing: _num(_piecesServing),
        piecesPerPack: _num(_piecesPack),
        packWeightG: _num(_packG),
        // typed pack info wins over what the label/online data said
        servingsPerPack: _num(_piecesPack) == null && _num(_packG) == null ? _servingsPerPack : null,
      );
      final row = await widget.repo.saveMyFood(
        id: widget.editId,
        piecesPerServing: pack.piecesPerServing,
        servingsPerPack: pack.servingsPerPack,
        barcode: _barcode,
        isDaily: _isDaily,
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
      if (mounted) {
        Navigator.pop(context, _MyFoodResult(food: Food.fromMyRow(row), logNow: _logNow));
      }
    } catch (_) {
      if (mounted) {
        setState(() => _saving = false);
        ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text("Couldn't save. Check your internet and try again.")));
      }
    }
  }

  Future<void> _delete() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        backgroundColor: LyfeColors.surface,
        title: Text('Delete ${_name.text.trim()}?'),
        content: const Text('Your past logs keep their numbers. It just leaves "my foods".'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('cancel')),
          TextButton(
              onPressed: () => Navigator.pop(c, true),
              child: const Text('delete', style: TextStyle(color: LyfeColors.peach))),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    setState(() => _saving = true);
    try {
      await widget.repo.deleteMyFood(widget.editId!);
      if (mounted) Navigator.pop(context, const _MyFoodResult(deleted: true));
    } catch (_) {
      if (mounted) {
        setState(() => _saving = false);
        ScaffoldMessenger.of(context)
            .showSnackBar(const SnackBar(content: Text("Couldn't delete. Try again.")));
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
                Text(
                    _editing
                        ? 'edit my food'
                        : widget.initial == null
                            ? 'add my own food'
                            : 'label read ✓',
                    style: lyfeDisplay(22)),
                const SizedBox(height: 4),
                Text(
                  _editing
                      ? 'Fix any number. Past logs stay as they were.'
                      : widget.initial == null
                          ? 'Know the calories? Add it once, then log it in one tap forever. '
                              'Only name and kcal are needed — the rest is optional, for ONE serving.'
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
                      decoration: const InputDecoration(labelText: 'one serving is… (1 pack)'),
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
                  _numField('pieces in 1 serving', _piecesServing),
                  const SizedBox(width: 10),
                  _numField('pieces in pack', _piecesPack),
                  const SizedBox(width: 10),
                  _numField('pack grams', _packG),
                ]),
                const Padding(
                  padding: EdgeInsets.only(top: 4),
                  child: Text('Optional: for biscuits, rusks, slices. Then you can log "2 pieces" or "whole pack".',
                      style: TextStyle(fontSize: 11, color: LyfeColors.muted)),
                ),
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
                const SizedBox(height: 8),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  value: _isDaily,
                  onChanged: (v) => setState(() => _isDaily = v),
                  activeThumbColor: LyfeColors.lime,
                  title: const Text('⭐ I have this often', style: TextStyle(fontWeight: FontWeight.w700)),
                  subtitle: const Text('shows at the top of Log under "your usuals"',
                      style: TextStyle(fontSize: 12, color: LyfeColors.muted)),
                ),
                const SizedBox(height: 6),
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
                if (!_editing)
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    value: _logNow,
                    onChanged: (v) => setState(() => _logNow = v),
                    activeThumbColor: LyfeColors.lime,
                    title: const Text('also log it now', style: TextStyle(fontWeight: FontWeight.w700)),
                    subtitle: const Text('save it AND add it to today',
                        style: TextStyle(fontSize: 12, color: LyfeColors.muted)),
                  ),
                GradientButton(
                    label: _editing ? 'save changes' : (_logNow ? 'save & log' : 'save to my foods'),
                    loading: _saving,
                    onPressed: _save),
                if (_editing)
                  TextButton(
                    onPressed: _saving ? null : _delete,
                    child: const Text('delete this food', style: TextStyle(color: LyfeColors.peach)),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
