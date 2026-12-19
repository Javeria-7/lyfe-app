import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../app/theme.dart';
import '../../widgets/gradient_button.dart';
import '../../widgets/step_progress.dart';
import '../nutrients/nutrients.dart';
import '../onboarding/onboarding_widgets.dart';
import 'admin_repository.dart';

/// Owner panel: numbers, food list, feedback inbox, announcement. Works on phone.
class AdminScreen extends StatefulWidget {
  const AdminScreen({super.key});

  @override
  State<AdminScreen> createState() => _AdminScreenState();
}

class _AdminScreenState extends State<AdminScreen> {
  final _repo = AdminRepository();
  bool? _allowed;

  @override
  void initState() {
    super.initState();
    _repo.isAdmin().then((ok) {
      if (mounted) setState(() => _allowed = ok);
    });
  }

  @override
  Widget build(BuildContext context) {
    if (_allowed == null) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }
    if (_allowed == false) {
      return Scaffold(
        body: Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Text('This page is only for the app owner.'),
              TextButton(onPressed: () => context.go('/settings'), child: const Text('Back')),
            ],
          ),
        ),
      );
    }
    return DefaultTabController(
      length: 4,
      child: Scaffold(
        body: SafeArea(
          child: Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 12, 20, 4),
                child: Row(
                  children: [
                    LyfeBackButton(onPressed: () => context.go('/settings')),
                    const SizedBox(width: 12),
                    Text('owner panel', style: lyfeDisplay(26)),
                  ],
                ),
              ),
              const TabBar(
                isScrollable: true,
                tabAlignment: TabAlignment.start,
                indicatorColor: LyfeColors.violet,
                labelColor: LyfeColors.text,
                unselectedLabelColor: LyfeColors.muted,
                tabs: [
                  Tab(text: 'overview'),
                  Tab(text: 'foods'),
                  Tab(text: 'feedback'),
                  Tab(text: 'announce'),
                ],
              ),
              Expanded(
                child: TabBarView(
                  children: [
                    _Overview(repo: _repo),
                    _Foods(repo: _repo),
                    _Feedback(repo: _repo),
                    _Announce(repo: _repo),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

// ---------------- overview ----------------
class _Overview extends StatefulWidget {
  const _Overview({required this.repo});
  final AdminRepository repo;

  @override
  State<_Overview> createState() => _OverviewState();
}

class _OverviewState extends State<_Overview> {
  Map<String, dynamic>? _s;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final s = await widget.repo.stats();
      if (mounted) setState(() {
        _s = s;
        _error = null;
      });
    } catch (_) {
      if (mounted) setState(() => _error = "Couldn't load numbers. Pull down to retry.");
    }
  }

  Widget _card(String label, Object? value, Color color) => Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: LyfeColors.field,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: color.withValues(alpha: 0.35)),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Text('${value ?? 0}', style: lyfeDisplay(28).copyWith(color: color)),
            const SizedBox(height: 4),
            Text(label, style: const TextStyle(fontSize: 12, color: LyfeColors.muted)),
          ],
        ),
      );

  @override
  Widget build(BuildContext context) {
    final s = _s;
    return RefreshIndicator(
      onRefresh: _load,
      child: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          if (_error != null) Text(_error!, style: const TextStyle(color: LyfeColors.peach)),
          if (s == null && _error == null) const Center(child: CircularProgressIndicator()),
          if (s != null)
            GridView.count(
              crossAxisCount: 2,
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              mainAxisSpacing: 10,
              crossAxisSpacing: 10,
              childAspectRatio: 1.6,
              children: [
                _card('total users', s['users'], LyfeColors.violet),
                _card('new this week', s['new_7d'], LyfeColors.pink),
                _card('finished setup', s['onboarded'], LyfeColors.lavender),
                _card('active today', s['active_today'], LyfeColors.lime),
                _card('active this week', s['active_7d'], LyfeColors.mint),
                _card('foods logged today', s['logs_today'], LyfeColors.cyan),
                _card('new feedback', s['feedback_new'], LyfeColors.peach),
                _card('foods in list', s['foods'], LyfeColors.soft),
              ],
            ),
          const SizedBox(height: 16),
          const Text('Counts only. No one’s private data is shown here.',
              style: TextStyle(fontSize: 12, color: LyfeColors.muted)),
        ],
      ),
    );
  }
}

// ---------------- foods ----------------
class _Foods extends StatefulWidget {
  const _Foods({required this.repo});
  final AdminRepository repo;

  @override
  State<_Foods> createState() => _FoodsState();
}

class _FoodsState extends State<_Foods> {
  final _search = TextEditingController();
  List<Map<String, dynamic>> _foods = [];
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    try {
      final f = await widget.repo.foods(_search.text);
      if (mounted) setState(() => _foods = f);
    } catch (_) {
      if (mounted) showLyfeError(context, "Couldn't load foods.");
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _edit([Map<String, dynamic>? food]) async {
    final saved = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      backgroundColor: LyfeColors.surface,
      shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(28))),
      builder: (_) => _FoodSheet(repo: widget.repo, food: food),
    );
    if (saved == true) _load();
  }

  Future<void> _delete(Map<String, dynamic> food) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        backgroundColor: LyfeColors.surface,
        title: Text('Delete ${food['name']}?'),
        content: const Text('Old logs keep their numbers. It just leaves the search list.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Cancel')),
          TextButton(
              onPressed: () => Navigator.pop(c, true),
              child: const Text('Delete', style: TextStyle(color: LyfeColors.peach))),
        ],
      ),
    );
    if (ok != true) return;
    try {
      await widget.repo.deleteFood(food['id'] as String);
      _load();
    } catch (_) {
      if (mounted) showLyfeError(context, "Couldn't delete.");
    }
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 8),
          child: Row(
            children: [
              Expanded(
                child: TextField(
                  controller: _search,
                  decoration: const InputDecoration(
                      hintText: 'search foods', prefixIcon: Icon(Icons.search)),
                  onSubmitted: (_) => _load(),
                ),
              ),
              const SizedBox(width: 8),
              IconButton.filled(
                onPressed: () => _edit(),
                icon: const Icon(Icons.add),
                style: IconButton.styleFrom(backgroundColor: LyfeColors.ctaStart),
              ),
            ],
          ),
        ),
        Expanded(
          child: _loading
              ? const Center(child: CircularProgressIndicator())
              : ListView.separated(
                  padding: const EdgeInsets.fromLTRB(20, 4, 20, 24),
                  itemCount: _foods.length,
                  separatorBuilder: (_, _) => const SizedBox(height: 6),
                  itemBuilder: (_, i) {
                    final f = _foods[i];
                    final unverified = '${f['source']}'.contains('verify');
                    return Material(
                      color: LyfeColors.field,
                      borderRadius: BorderRadius.circular(16),
                      child: ListTile(
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                        title: Text('${f['name']}', style: const TextStyle(fontWeight: FontWeight.w700)),
                        subtitle: Text(
                          '${f['kcal']} kcal /100 g · ${f['serving_name']} = ${f['serving_g']} g'
                          '${unverified ? ' · ⚠ verify' : ''}',
                          style: TextStyle(
                              fontSize: 12, color: unverified ? LyfeColors.peach : LyfeColors.muted),
                        ),
                        onTap: () => _edit(f),
                        trailing: IconButton(
                          icon: const Icon(Icons.delete_outline, color: LyfeColors.muted),
                          onPressed: () => _delete(f),
                        ),
                      ),
                    );
                  },
                ),
        ),
      ],
    );
  }
}

class _FoodSheet extends StatefulWidget {
  const _FoodSheet({required this.repo, this.food});
  final AdminRepository repo;
  final Map<String, dynamic>? food;

  @override
  State<_FoodSheet> createState() => _FoodSheetState();
}

class _FoodSheetState extends State<_FoodSheet> {
  static const _numbers = ['serving_g', 'kcal', 'protein_g', 'carbs_g', 'fat_g', 'sodium_mg'];
  static const _labels = {
    'serving_g': 'grams in 1 serving',
    'kcal': 'kcal per 100 g',
    'protein_g': 'protein g /100 g',
    'carbs_g': 'carbs g /100 g',
    'fat_g': 'fat g /100 g',
    'sodium_mg': 'sodium mg /100 g',
  };
  static final _microKeys = [for (final k in nutrientKeys) if (k != 'sodium_mg') k];
  late final Map<String, TextEditingController> _c;
  String _tag = 'balanced';
  bool _verified = false;
  bool _perServing = false; // restaurant data is usually "per burger", not per 100 g
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    final f = widget.food ?? {};
    _c = {
      for (final k in ['name', 'name_urdu', 'serving_name', ..._numbers, ..._microKeys])
        k: TextEditingController(text: f[k] == null ? '' : '${f[k]}'),
    };
    _tag = (f['tag'] as String?) ?? 'balanced';
    _verified = f.isNotEmpty && !'${f['source']}'.contains('verify');
  }

  @override
  void dispose() {
    for (final c in _c.values) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _save() async {
    final name = _c['name']!.text.trim();
    final serving = _c['serving_name']!.text.trim();
    final nums = {for (final k in [..._numbers, ..._microKeys]) k: double.tryParse(_c[k]!.text.trim())};
    final grams = nums['serving_g'];
    if (name.isEmpty || serving.isEmpty || grams == null || grams <= 0 || nums['kcal'] == null) {
      showLyfeError(context, 'Name, serving, grams and kcal are needed.');
      return;
    }
    if (_perServing) {
      // The database stores per 100 g, so convert: value × 100 ÷ grams.
      for (final k in nums.keys.where((k) => k != 'serving_g').toList()) {
        final v = nums[k];
        if (v != null) nums[k] = double.parse((v * 100 / grams).toStringAsFixed(1));
      }
    }
    final id = (widget.food?['id'] as String?) ??
        name.toLowerCase().replaceAll(RegExp(r'[^a-z0-9]+'), '_').replaceAll(RegExp(r'^_|_$'), '');
    setState(() => _saving = true);
    try {
      await widget.repo.saveFood({
        'id': id,
        'name': name,
        'name_urdu': _c['name_urdu']!.text.trim().isEmpty ? null : _c['name_urdu']!.text.trim(),
        'serving_name': serving,
        ...nums,
        'tag': _tag,
        'source': _verified ? 'Verified by owner' : 'ESTIMATE - verify',
      });
      if (mounted) Navigator.pop(context, true);
    } catch (_) {
      if (mounted) {
        setState(() => _saving = false);
        showLyfeError(context, "Couldn't save. Check the numbers.");
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    Widget field(String k, String label, {bool number = false}) => Padding(
          padding: const EdgeInsets.only(bottom: 8),
          child: TextField(
            controller: _c[k],
            keyboardType: number ? const TextInputType.numberWithOptions(decimal: true) : null,
            decoration: InputDecoration(labelText: label),
          ),
        );
    return Padding(
      padding: EdgeInsets.fromLTRB(20, 20, 20, 20 + MediaQuery.of(context).viewInsets.bottom),
      child: SingleChildScrollView(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(widget.food == null ? 'add a food' : 'edit food', style: lyfeDisplay(22)),
            const SizedBox(height: 12),
            field('name', 'name'),
            field('name_urdu', 'name in Urdu (optional)'),
            field('serving_name', 'serving, e.g. "1 bowl"'),
            SwitchCard(
              title: 'my numbers are for 1 serving',
              subtitle: 'e.g. "1 zinger = 450 kcal". Off = numbers per 100 g',
              value: _perServing,
              onChanged: (v) => setState(() => _perServing = v),
            ),
            const SizedBox(height: 8),
            for (final k in _numbers)
              field(k, _perServing ? _labels[k]!.replaceAll('per 100 g', 'per serving').replaceAll('/100 g', 'per serving') : _labels[k]!,
                  number: true),
            ExpansionTile(
              tilePadding: EdgeInsets.zero,
              title: const Text('vitamins, minerals, sugar (optional)',
                  style: TextStyle(fontWeight: FontWeight.w700, fontSize: 14)),
              subtitle: Text(_perServing ? 'per serving' : 'per 100 g',
                  style: const TextStyle(fontSize: 12, color: LyfeColors.muted)),
              children: [
                for (final k in _microKeys)
                  field(k, '${nutrientByKey(k).emoji} ${nutrientByKey(k).label} (${nutrientByKey(k).unit})',
                      number: true),
              ],
            ),
            const SizedBox(height: 4),
            PillChoices(
              options: const [('nourishing', 'nourishing'), ('balanced', 'balanced'), ('treat', 'treat')],
              isSelected: (t) => t == _tag,
              onTap: (t) => setState(() => _tag = t),
            ),
            const SizedBox(height: 8),
            SwitchCard(
              title: 'numbers checked',
              subtitle: 'turn on once you verified them from a trusted source',
              value: _verified,
              onChanged: (v) => setState(() => _verified = v),
            ),
            const SizedBox(height: 16),
            GradientButton(label: 'save food', loading: _saving, onPressed: _save),
          ],
        ),
      ),
    );
  }
}

// ---------------- feedback ----------------
class _Feedback extends StatefulWidget {
  const _Feedback({required this.repo});
  final AdminRepository repo;

  @override
  State<_Feedback> createState() => _FeedbackState();
}

class _FeedbackState extends State<_Feedback> {
  List<Map<String, dynamic>>? _items;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final f = await widget.repo.feedback();
      if (mounted) setState(() => _items = f);
    } catch (_) {
      if (mounted) setState(() => _items = []);
    }
  }

  @override
  Widget build(BuildContext context) {
    final items = _items;
    if (items == null) return const Center(child: CircularProgressIndicator());
    return RefreshIndicator(
      onRefresh: _load,
      child: items.isEmpty
          ? ListView(children: const [
              SizedBox(height: 80),
              Center(child: Text('No feedback yet.', style: TextStyle(color: LyfeColors.muted))),
            ])
          : ListView.separated(
              padding: const EdgeInsets.all(20),
              itemCount: items.length,
              separatorBuilder: (_, _) => const SizedBox(height: 8),
              itemBuilder: (_, i) {
                final f = items[i];
                final done = f['status'] == 'done';
                final when = DateTime.tryParse('${f['created_at']}')?.toLocal();
                return Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: LyfeColors.field,
                    borderRadius: BorderRadius.circular(18),
                    border: Border.all(
                        color: done ? LyfeColors.border : LyfeColors.peach.withValues(alpha: 0.5)),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('${f['message']}',
                          style: TextStyle(color: done ? LyfeColors.muted : LyfeColors.text)),
                      const SizedBox(height: 8),
                      Row(
                        children: [
                          Text(
                            when == null ? '' : '${when.day}/${when.month} ${when.hour}:${when.minute.toString().padLeft(2, '0')}',
                            style: const TextStyle(fontSize: 11, color: LyfeColors.muted),
                          ),
                          const Spacer(),
                          TextButton(
                            onPressed: () async {
                              await widget.repo.setFeedbackStatus(f['id'] as int, done ? 'new' : 'done');
                              _load();
                            },
                            child: Text(done ? 'mark new' : 'mark done'),
                          ),
                          IconButton(
                            icon: const Icon(Icons.delete_outline, size: 20, color: LyfeColors.muted),
                            onPressed: () async {
                              await widget.repo.deleteFeedback(f['id'] as int);
                              _load();
                            },
                          ),
                        ],
                      ),
                    ],
                  ),
                );
              },
            ),
    );
  }
}

// ---------------- announcement ----------------
class _Announce extends StatefulWidget {
  const _Announce({required this.repo});
  final AdminRepository repo;

  @override
  State<_Announce> createState() => _AnnounceState();
}

class _AnnounceState extends State<_Announce> {
  final _text = TextEditingController();
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    widget.repo.announcement().then((t) {
      if (mounted) _text.text = t;
    }).catchError((_) {});
  }

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  Future<void> _save(String value) async {
    setState(() => _saving = true);
    try {
      await widget.repo.setAnnouncement(value);
      if (mounted) {
        _text.text = value;
        showLyfeError(context, value.isEmpty ? 'Announcement removed.' : 'Everyone will see it on Today.');
      }
    } catch (_) {
      if (mounted) showLyfeError(context, "Couldn't save.");
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.all(20),
      children: [
        const Text('A short message at the top of everyone’s Today screen. '
            'For example: "Ramadan mode is here 🌙" or "Coach is down for 1 hour".',
            style: TextStyle(color: LyfeColors.soft)),
        const SizedBox(height: 12),
        TextField(
          controller: _text,
          maxLength: 160,
          maxLines: 3,
          decoration: const InputDecoration(hintText: 'type the announcement'),
        ),
        const SizedBox(height: 8),
        GradientButton(label: 'show to everyone', loading: _saving, onPressed: () => _save(_text.text.trim())),
        const SizedBox(height: 8),
        TextButton(onPressed: _saving ? null : () => _save(''), child: const Text('remove announcement')),
      ],
    );
  }
}
