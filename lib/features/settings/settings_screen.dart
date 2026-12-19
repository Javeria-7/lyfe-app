import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../app/theme.dart';
import '../../widgets/step_progress.dart';
import '../admin/admin_repository.dart';
import '../feedback/feedback_sheet.dart';
import '../onboarding/onboarding_data.dart';
import '../onboarding/onboarding_widgets.dart';

/// Settings: edit profile, hide numbers, Ramadan mode, cycle, delete my data.
class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key});

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  SupabaseClient get _db => Supabase.instance.client;
  Map<String, dynamic>? _profile;
  bool _isAdmin = false;

  @override
  void initState() {
    super.initState();
    _load();
    AdminRepository().isAdmin().then((ok) {
      if (mounted) setState(() => _isAdmin = ok);
    });
  }

  Future<void> _load() async {
    try {
      final row = await _db.from('profiles').select().eq('id', _db.auth.currentUser!.id).single();
      if (mounted) setState(() => _profile = row);
    } catch (_) {
      if (mounted) showLyfeError(context, "Couldn't load settings. Check your internet.");
    }
  }

  /// Save one setting, and show it straight away.
  Future<void> _set(String column, Object? value) async {
    final old = _profile![column];
    setState(() => _profile![column] = value);
    try {
      await _db.from('profiles').update({column: value}).eq('id', _db.auth.currentUser!.id);
    } catch (_) {
      if (mounted) {
        setState(() => _profile![column] = old);
        showLyfeError(context, "Couldn't save. Check your internet.");
      }
    }
  }

  Future<void> _pickTime(String column, String help) async {
    final parts = (_profile![column] as String?)?.split(':');
    final initial = parts != null && parts.length == 2
        ? TimeOfDay(hour: int.parse(parts[0]), minute: int.parse(parts[1]))
        : TimeOfDay.now();
    final t = await showTimePicker(context: context, initialTime: initial, helpText: help);
    if (t != null) {
      await _set(column,
          '${t.hour.toString().padLeft(2, '0')}:${t.minute.toString().padLeft(2, '0')}');
    }
  }

  void _editProfile() {
    onboarding
      ..loadFrom(_profile!)
      ..editing = true;
    context.go('/onboarding/basics');
  }

  Future<void> _deleteEverything() async {
    final controller = TextEditingController();
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: LyfeColors.surface,
        title: const Text('Delete my account and data?'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('This permanently deletes your profile, food, water, weight, workout, '
                'cycle and notes. It cannot be undone.\n\nType DELETE to confirm.'),
            const SizedBox(height: 12),
            TextField(controller: controller, autofocus: true),
          ],
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Cancel')),
          TextButton(
            onPressed: () => Navigator.pop(context, controller.text.trim() == 'DELETE'),
            child: const Text('Delete forever', style: TextStyle(color: LyfeColors.peach)),
          ),
        ],
      ),
    );
    controller.dispose();
    if (confirmed != true) return;
    try {
      await _db.functions.invoke('delete-account', body: {'confirm': 'DELETE'});
      await _db.auth.signOut(); // router goes back to Welcome
    } catch (_) {
      if (mounted) showLyfeError(context, "Couldn't delete right now. Try again later.");
    }
  }

  Widget _section(String title) => Padding(
        padding: const EdgeInsets.fromLTRB(4, 18, 4, 8),
        child: Text(title,
            style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: LyfeColors.muted)),
      );

  Widget _tile(String title, String subtitle, {VoidCallback? onTap, Widget? trailing, Color? color}) =>
      Material(
        color: LyfeColors.field,
        borderRadius: BorderRadius.circular(18),
        child: ListTile(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
          title: Text(title, style: TextStyle(fontWeight: FontWeight.w700, color: color)),
          subtitle: Text(subtitle, style: const TextStyle(fontSize: 12, color: LyfeColors.muted)),
          trailing: trailing ?? const Icon(Icons.chevron_right_rounded, color: LyfeColors.muted),
          onTap: onTap,
        ),
      );

  @override
  Widget build(BuildContext context) {
    final p = _profile;
    return Scaffold(
      body: SafeArea(
        child: p == null
            ? const Center(child: CircularProgressIndicator())
            : ListView(
                padding: const EdgeInsets.fromLTRB(20, 12, 20, 32),
                children: [
                  Row(
                    children: [
                      LyfeBackButton(onPressed: () => context.go('/today')),
                      const SizedBox(width: 12),
                      Text('settings', style: lyfeDisplay(26)),
                    ],
                  ),
                  _section('you'),
                  _tile('Edit my profile', 'age, weight, goal, routine, health',
                      onTap: _editProfile),
                  _section('how the app feels'),
                  SwitchCard(
                    title: 'hide numbers',
                    subtitle: 'show % of your plan instead of calories',
                    value: p['hide_numbers'] as bool? ?? false,
                    onChanged: (v) => _set('hide_numbers', v),
                  ),
                  const SizedBox(height: 8),
                  SwitchCard(
                    title: 'Ramadan mode',
                    subtitle: 'iftar plan, suhoor ideas, water timing',
                    value: p['ramadan_mode'] as bool? ?? false,
                    onChanged: (v) => _set('ramadan_mode', v),
                  ),
                  if (p['ramadan_mode'] == true) ...[
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        Expanded(
                          child: _tile('suhoor ends', (p['suhoor_time'] as String?) ?? 'set time',
                              onTap: () => _pickTime('suhoor_time', 'Suhoor ends at'),
                              trailing: const Icon(Icons.schedule, color: LyfeColors.muted)),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: _tile('iftar', (p['iftar_time'] as String?) ?? 'set time',
                              onTap: () => _pickTime('iftar_time', 'Iftar at'),
                              trailing: const Icon(Icons.schedule, color: LyfeColors.muted)),
                        ),
                      ],
                    ),
                  ],
                  if (p['sex'] == 'female') ...[
                    const SizedBox(height: 8),
                    SwitchCard(
                      title: 'cycle syncing',
                      subtitle: 'period, phases and tips in Rhythm',
                      value: p['cycle_sync'] as bool? ?? false,
                      onChanged: (v) => _set('cycle_sync', v),
                    ),
                  ],
                  _section('help'),
                  _tile('Send feedback', 'something broken or missing? tell us',
                      onTap: () => showFeedbackSheet(context)),
                  if (_isAdmin) ...[
                    const SizedBox(height: 8),
                    _tile('Owner panel', 'users, foods, feedback, announcements',
                        onTap: () => context.go('/admin'), color: LyfeColors.lime),
                  ],
                  _section('privacy'),
                  SwitchCard(
                    title: "help improve Lyfe's AI",
                    subtitle: 'anonymous, off unless you turn it on',
                    value: p['ai_improve_opt_in'] as bool? ?? false,
                    onChanged: (v) => _set('ai_improve_opt_in', v),
                  ),
                  const SizedBox(height: 8),
                  _tile('Delete my account and data', 'gone from our servers, not just hidden',
                      onTap: _deleteEverything, color: LyfeColors.peach),
                  const SizedBox(height: 8),
                  _tile('Log out', _db.auth.currentUser?.email ?? '',
                      onTap: () => _db.auth.signOut()),
                ],
              ),
      ),
    );
  }
}
