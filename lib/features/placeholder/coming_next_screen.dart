import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../app/theme.dart';
import '../../widgets/glow_rings.dart';

/// Temporary screen for parts we haven't built yet.
class ComingNextScreen extends StatelessWidget {
  const ComingNextScreen({super.key, required this.title, required this.message});

  final String title;
  final String message;

  @override
  Widget build(BuildContext context) {
    final email = Supabase.instance.client.auth.currentUser?.email ?? '';
    return Scaffold(
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const GlowRings(size: 120),
              const SizedBox(height: 24),
              Text(title, style: lyfeDisplay(28)),
              const SizedBox(height: 10),
              Text(message,
                  textAlign: TextAlign.center,
                  style: const TextStyle(color: LyfeColors.soft, height: 1.5)),
              const SizedBox(height: 8),
              Text(email, style: const TextStyle(color: LyfeColors.muted, fontSize: 12)),
              const SizedBox(height: 24),
              TextButton(
                // Router sends you back to Welcome automatically after sign-out.
                onPressed: () => Supabase.instance.client.auth.signOut(),
                child: const Text('Log out', style: TextStyle(color: LyfeColors.lavender)),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
