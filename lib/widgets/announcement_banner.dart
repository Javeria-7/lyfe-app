import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../app/theme.dart';

/// Shows the owner's announcement (set in the owner panel) on Today.
/// Shows nothing when there is no announcement or no internet.
class AnnouncementBanner extends StatefulWidget {
  const AnnouncementBanner({super.key});

  @override
  State<AnnouncementBanner> createState() => _AnnouncementBannerState();
}

class _AnnouncementBannerState extends State<AnnouncementBanner> {
  String _text = '';
  bool _closed = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final row = await Supabase.instance.client
          .from('app_settings')
          .select('value')
          .eq('key', 'announcement')
          .maybeSingle();
      if (mounted) setState(() => _text = ((row?['value'] as String?) ?? '').trim());
    } catch (_) {
      // no banner is fine
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_text.isEmpty || _closed) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: Container(
        padding: const EdgeInsets.fromLTRB(14, 10, 4, 10),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(18),
          gradient: LinearGradient(colors: [
            LyfeColors.ctaStart.withValues(alpha: 0.35),
            LyfeColors.ctaEnd.withValues(alpha: 0.25),
          ]),
          border: Border.all(color: LyfeColors.violet.withValues(alpha: 0.4)),
        ),
        child: Row(
          children: [
            const Icon(Icons.campaign_rounded, color: LyfeColors.lavender, size: 20),
            const SizedBox(width: 10),
            Expanded(child: Text(_text, style: const TextStyle(fontSize: 13))),
            IconButton(
              visualDensity: VisualDensity.compact,
              icon: const Icon(Icons.close, size: 18, color: LyfeColors.muted),
              onPressed: () => setState(() => _closed = true),
            ),
          ],
        ),
      ),
    );
  }
}
