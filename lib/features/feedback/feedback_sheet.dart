import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../app/theme.dart';
import '../../widgets/gradient_button.dart';
import '../onboarding/onboarding_widgets.dart';

/// "Send feedback": users tell the owner what's broken or what they want.
Future<void> showFeedbackSheet(BuildContext context) => showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: LyfeColors.surface,
      shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(28))),
      builder: (_) => const _FeedbackSheet(),
    );

class _FeedbackSheet extends StatefulWidget {
  const _FeedbackSheet();

  @override
  State<_FeedbackSheet> createState() => _FeedbackSheetState();
}

class _FeedbackSheetState extends State<_FeedbackSheet> {
  final _text = TextEditingController();
  bool _sending = false;

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  Future<void> _send() async {
    final msg = _text.text.trim();
    if (msg.isEmpty) return;
    setState(() => _sending = true);
    try {
      await Supabase.instance.client.from('feedback').insert({'message': msg});
      if (mounted) {
        final messenger = ScaffoldMessenger.of(context);
        Navigator.pop(context);
        messenger.showSnackBar(const SnackBar(content: Text('Thank you! We read every message 💜')));
      }
    } catch (_) {
      if (mounted) {
        setState(() => _sending = false);
        showLyfeError(context, "Couldn't send. Check your internet.");
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.fromLTRB(20, 20, 20, 20 + MediaQuery.of(context).viewInsets.bottom),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text('send feedback', style: lyfeDisplay(22)),
          const SizedBox(height: 6),
          const Text('Something broken, confusing, or missing? Tell us.',
              style: TextStyle(color: LyfeColors.soft)),
          const SizedBox(height: 12),
          TextField(
            controller: _text,
            autofocus: true,
            maxLines: 5,
            maxLength: 2000,
            decoration: const InputDecoration(hintText: 'type here…'),
          ),
          const SizedBox(height: 8),
          GradientButton(label: 'send', loading: _sending, onPressed: _send),
        ],
      ),
    );
  }
}
