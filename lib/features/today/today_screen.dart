import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../app/theme.dart';
import '../ramadan/ramadan_card.dart';
import 'today_repository.dart';
import 'today_widgets.dart';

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

  Future<void> _addWater() async {
    final data = _data;
    if (data == null) return;
    // Show it straight away (feels instant), then save in the background.
    setState(() {
      _addingWater = true;
      _data = data.withWater(data.waterMl + WaterCard.glassMl);
    });
    try {
      await _repo.addWater(WaterCard.glassMl);
    } catch (_) {
      if (mounted) {
        setState(() => _data = data); // undo
        ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text("Couldn't save that glass. Try again.")));
      }
    } finally {
      if (mounted) setState(() => _addingWater = false);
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
              if (data.ramadanMode) ...[
                const SizedBox(height: 18),
                RamadanCard(iftarTime: data.iftarTime, suhoorTime: data.suhoorTime),
              ],
              const SizedBox(height: 18),
              WaterCard(
                ml: data.waterMl,
                targetMl: data.waterTargetMl,
                onAdd: _addWater,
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
