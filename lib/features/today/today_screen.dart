import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../app/theme.dart';
import '../ramadan/ramadan_card.dart';
import 'today_repository.dart';
import 'eighty_twenty_card.dart';
import 'today_widgets.dart';
import '../../widgets/announcement_banner.dart';

/// Screen 8 · Today: calories left, macros, sodium and water.
class TodayScreen extends StatefulWidget {
  const TodayScreen({super.key});

  @override
  State<TodayScreen> createState() => _TodayScreenState();
}

class _TodayScreenState extends State<TodayScreen> {
  final _repo = TodayRepository();
  TodaySnapshot? _data;
  String? _error;
  bool _addingWater = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final data = await _repo.load();
      if (mounted) setState(() {
        _data = data;
        _error = null;
      });
    } catch (e) {
      if (mounted) setState(() => _error = "Couldn't load today. Pull down to try again.");
    }
  }

  Future<void> _addWater([int ml = WaterCard.glassMl]) async {
    final data = _data;
    if (data == null || _addingWater) return;
    // Show it straight away (feels instant), then save in the background.
    setState(() {
      _addingWater = true;
      _data = data.withWater(data.waterMl + ml);
    });
    try {
      await _repo.addWater(ml);
    } catch (_) {
      if (mounted) {
        setState(() => _data = data); // undo
        ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text("Couldn't save that. Try again.")));
      }
    } finally {
      if (mounted) setState(() => _addingWater = false);
    }
  }

  Future<void> _undoWater() async {
    final data = _data;
    if (data == null) return;
    try {
      final removed = await _repo.removeLastWater();
      if (!mounted) return;
      setState(() => _data = data.withWater((data.waterMl - removed).clamp(0, 100000)));
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: Text(removed == 0 ? 'No water logged today yet.' : 'Removed $removed ml.')));
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(const SnackBar(content: Text("Couldn't undo. Try again.")));
      }
    }
  }

  /// Exact amounts: bottle sizes, any ml, or undo the last one.
  Future<void> _openWater() async {
    final result = await showModalBottomSheet<int>(
      context: context,
      isScrollControlled: true,
      backgroundColor: LyfeColors.surface,
      shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(28))),
      builder: (_) => const _WaterSheet(),
    );
    if (result == null) return;
    if (result == -1) {
      await _undoWater();
    } else {
      await _addWater(result);
    }
  }

  void _openMenu() {
    showModalBottomSheet(
      context: context,
      backgroundColor: LyfeColors.surface,
      builder: (context) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(Icons.insights_rounded),
              title: const Text('Weekly insights'),
              onTap: () {
                Navigator.pop(context);
                this.context.go('/insights');
              },
            ),
            ListTile(
              leading: const Icon(Icons.tune_rounded),
              title: const Text('My goals & macros'),
              onTap: () {
                Navigator.pop(context);
                this.context.go('/goals');
              },
            ),
            ListTile(
              leading: const Icon(Icons.local_fire_department_outlined),
              title: const Text('My maintenance'),
              onTap: () {
                Navigator.pop(context);
                this.context.go('/maintenance');
              },
            ),
            ListTile(
              leading: const Icon(Icons.settings_outlined),
              title: const Text('Settings'),
              onTap: () {
                Navigator.pop(context);
                this.context.go('/settings');
              },
            ),
            ListTile(
              leading: const Icon(Icons.logout_rounded),
              title: const Text('Log out'),
              onTap: () {
                Navigator.pop(context);
                Supabase.instance.client.auth.signOut();
              },
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final data = _data;
    return SafeArea(
      child: RefreshIndicator(
        onRefresh: _load,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 24),
          children: [
            _Header(name: data?.firstName, onMenu: _openMenu),
            const SizedBox(height: 18),
            const AnnouncementBanner(),
            if (_error != null)
              Padding(
                padding: const EdgeInsets.only(top: 60),
                child: Text(_error!, textAlign: TextAlign.center,
                    style: const TextStyle(color: LyfeColors.soft)),
              )
            else if (data == null)
              const Padding(
                padding: EdgeInsets.only(top: 80),
                child: Center(child: CircularProgressIndicator()),
              )
            else ...[
              Center(
                child: CalorieRing(
                  eaten: data.kcal,
                  target: data.plan.calories,
                  hideNumbers: data.hideNumbers,
                ),
              ),
              const SizedBox(height: 18),
              Row(
                children: [
                  Expanded(child: MacroBar(label: 'protein', value: data.proteinG,
                      target: data.plan.proteinG, color: LyfeColors.violet, hideNumbers: data.hideNumbers)),
                  const SizedBox(width: 14),
                  Expanded(child: MacroBar(label: 'carbs', value: data.carbsG,
                      target: data.plan.carbsG, color: LyfeColors.peach, hideNumbers: data.hideNumbers)),
                  const SizedBox(width: 14),
                  Expanded(child: MacroBar(label: 'fat', value: data.fatG,
                      target: data.plan.fatG, color: LyfeColors.mint, hideNumbers: data.hideNumbers)),
                ],
              ),
              const SizedBox(height: 14),
              Material(
                color: LyfeColors.field,
                borderRadius: BorderRadius.circular(18),
                child: InkWell(
                  borderRadius: BorderRadius.circular(18),
                  onTap: () => context.go('/nutrients'),
                  child: const Padding(
                    padding: EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                    child: Row(
                      children: [
                        Text('🍊🩸🦴', style: TextStyle(fontSize: 16)),
                        SizedBox(width: 10),
                        Expanded(
                          child: Text('vitamins, minerals & my focus (skin, hair…)',
                              style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700)),
                        ),
                        Icon(Icons.chevron_right_rounded, color: LyfeColors.muted),
                      ],
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 10),
              Material(
                color: LyfeColors.field,
                borderRadius: BorderRadius.circular(18),
                child: InkWell(
                  borderRadius: BorderRadius.circular(18),
                  onTap: () => context.go('/focus'),
                  child: const Padding(
                    padding: EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                    child: Row(
                      children: [
                        Text('✨💇💪', style: TextStyle(fontSize: 16)),
                        SizedBox(width: 10),
                        Expanded(
                          child: Text('my focus: skin, hair, muscle, bloating…',
                              style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700)),
                        ),
                        Icon(Icons.chevron_right_rounded, color: LyfeColors.muted),
                      ],
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 10),
              EightyTwentyCard(dailyCalories: data.plan.calories),
              if (data.ramadanMode) ...[
                const SizedBox(height: 18),
                RamadanCard(iftarTime: data.iftarTime, suhoorTime: data.suhoorTime),
              ],
              const SizedBox(height: 18),
              WaterCard(
                ml: data.waterMl,
                targetMl: data.waterTargetMl,
                onAdd: () => _addWater(),
                onOpen: _openWater,
                busy: _addingWater,
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: InfoTile(
                      label: 'sodium',
                      value: '${data.sodiumMg.round()} / ${data.plan.sodiumLimitMg} mg',
                      note: data.sodiumMg > data.plan.sodiumLimitMg
                          ? 'over your limit today'
                          : data.sodiumMg > data.plan.sodiumLimitMg * 0.8
                              ? 'getting close, go easy'
                              : 'looking good',
                      noteColor: data.sodiumMg > data.plan.sodiumLimitMg * 0.8
                          ? const Color(0xFFFFC7A8)
                          : const Color(0xFF9DF0D2),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: InfoTile(
                      label: 'meals logged',
                      value: '${data.foodCount} today',
                      note: data.foodCount == 0 ? 'log your first meal' : 'keep going',
                      noteColor: LyfeColors.lavender,
                    ),
                  ),
                ],
              ),
              if (data.foodCount == 0) ...[
                const SizedBox(height: 14),
                Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(color: const Color(0xFF2E2640)),
                  ),
                  child: const Row(
                    children: [
                      Icon(Icons.auto_awesome_rounded, color: LyfeColors.lime, size: 20),
                      SizedBox(width: 12),
                      Expanded(
                        child: Text(
                          'Your ring fills up as you log food. Tap Log below to add your first meal.',
                          style: TextStyle(fontSize: 13, height: 1.45, color: Color(0xFFD7CDE6)),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ],
          ],
        ),
      ),
    );
  }
}

/// "Monday, 14 Dec" without extra packages.
String _todayLabel() {
  const days = ['Monday', 'Tuesday', 'Wednesday', 'Thursday', 'Friday', 'Saturday', 'Sunday'];
  const months = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];
  final now = DateTime.now();
  return '${days[now.weekday - 1]}, ${now.day} ${months[now.month - 1]}';
}

class _Header extends StatelessWidget {
  const _Header({required this.name, required this.onMenu});

  final String? name;
  final VoidCallback onMenu;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(_todayLabel(),
                  style: const TextStyle(fontSize: 13, color: LyfeColors.muted)),
              const SizedBox(height: 2),
              Text(name == null ? 'hey' : 'hey $name', style: lyfeDisplay(26)),
            ],
          ),
        ),
        Material(
          color: LyfeColors.surface,
          borderRadius: BorderRadius.circular(14),
          child: IconButton(
            tooltip: 'Menu',
            onPressed: onMenu,
            icon: const Icon(Icons.more_horiz_rounded, color: LyfeColors.lavender),
          ),
        ),
      ],
    );
  }
}

/// Bottom sheet for water: quick sizes, exact ml, undo. Returns ml, or -1 for undo.
class _WaterSheet extends StatefulWidget {
  const _WaterSheet();

  @override
  State<_WaterSheet> createState() => _WaterSheetState();
}

class _WaterSheetState extends State<_WaterSheet> {
  static const _sizes = [
    (100, 'sip · 100'),
    (200, 'cup · 200'),
    (250, 'glass · 250'),
    (330, 'can · 330'),
    (500, 'bottle · 500'),
    (750, 'big bottle · 750'),
    (1000, '1 litre'),
    (1500, '1.5 litre'),
  ];
  final _ml = TextEditingController();

  @override
  void dispose() {
    _ml.dispose();
    super.dispose();
  }

  void _addTyped() {
    final v = int.tryParse(_ml.text.trim());
    if (v == null || v <= 0 || v > 2000) {
      ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Type between 1 and 2000 ml.')));
      return;
    }
    Navigator.pop(context, v);
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.fromLTRB(20, 20, 20, 20 + MediaQuery.of(context).viewInsets.bottom),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text('add water', style: lyfeDisplay(22)),
          const SizedBox(height: 4),
          const Text('tap a size, or type the exact ml', style: TextStyle(color: LyfeColors.muted)),
          const SizedBox(height: 14),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final (ml, label) in _sizes)
                ActionChip(
                  label: Text(label),
                  avatar: const Icon(Icons.water_drop_outlined, size: 16, color: LyfeColors.cyan),
                  backgroundColor: LyfeColors.field,
                  side: BorderSide.none,
                  shape: const StadiumBorder(),
                  onPressed: () => Navigator.pop(context, ml),
                ),
            ],
          ),
          const SizedBox(height: 14),
          Row(
            children: [
              Expanded(
                child: TextField(
                  controller: _ml,
                  keyboardType: TextInputType.number,
                  decoration: const InputDecoration(hintText: 'exact amount', suffixText: 'ml'),
                  onSubmitted: (_) => _addTyped(),
                ),
              ),
              const SizedBox(width: 8),
              FilledButton(
                onPressed: _addTyped,
                style: FilledButton.styleFrom(
                    backgroundColor: LyfeColors.cyan, foregroundColor: LyfeColors.bgDeep),
                child: const Text('add'),
              ),
            ],
          ),
          const SizedBox(height: 8),
          TextButton.icon(
            onPressed: () => Navigator.pop(context, -1),
            icon: const Icon(Icons.undo_rounded, size: 18),
            label: const Text('undo last water'),
          ),
        ],
      ),
    );
  }
}
