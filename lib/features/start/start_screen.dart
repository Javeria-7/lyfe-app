import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../app/theme.dart';
import '../../widgets/glow_rings.dart';

/// Shown for a moment after login: checks if onboarding is already done,
/// then goes to Today or to the onboarding screens.
class StartScreen extends StatefulWidget {
  const StartScreen({super.key});

  @override
  State<StartScreen> createState() => _StartScreenState();
}

class _StartScreenState extends State<StartScreen> {
  bool _failed = false;

  @override
  void initState() {
    super.initState();
    _check();
  }

  Future<void> _check() async {
    setState(() => _failed = false);
    final client = Supabase.instance.client;
    try {
      final row = await client
          .from('profiles')
          .select('onboarded_at')
          .eq('id', client.auth.currentUser!.id)
          .maybeSingle();
      if (!mounted) return;
      final done = row != null && row['onboarded_at'] != null;
      context.go(done ? '/today' : '/onboarding/basics');
    } catch (_) {
      if (mounted) setState(() => _failed = true);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const GlowRings(size: 120),
            const SizedBox(height: 20),
            if (_failed) ...[
              const Text("Couldn't connect. Check your internet.",
                  style: TextStyle(color: LyfeColors.soft)),
              TextButton(
                onPressed: _check,
                child: const Text('Try again', style: TextStyle(color: LyfeColors.lavender)),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
