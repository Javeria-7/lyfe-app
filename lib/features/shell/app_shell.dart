import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../app/theme.dart';

/// The frame around the main screens: content on top, menu at the bottom.
class AppShell extends StatelessWidget {
  const AppShell({super.key, required this.location, required this.child});

  final String location;
  final Widget child;

  static const _tabs = [
    (path: '/today', label: 'Today', icon: Icons.home_outlined, active: Icons.home_rounded),
    (path: '/log', label: 'Log', icon: Icons.add_box_outlined, active: Icons.add_box_rounded),
    (path: '/rhythm', label: 'Rhythm', icon: Icons.show_chart_rounded, active: Icons.show_chart_rounded),
    (path: '/coach', label: 'Coach', icon: Icons.auto_awesome_outlined, active: Icons.auto_awesome),
  ];

  @override
  Widget build(BuildContext context) {
    final index = _tabs.indexWhere((t) => location.startsWith(t.path)).clamp(0, _tabs.length - 1);
    return Scaffold(
      body: child,
      bottomNavigationBar: NavigationBarTheme(
        data: NavigationBarThemeData(
          backgroundColor: const Color(0xFF17121F),
          indicatorColor: LyfeColors.lime.withValues(alpha: 0.15),
          labelTextStyle: WidgetStateProperty.resolveWith((states) => TextStyle(
                fontSize: 12,
                fontWeight: states.contains(WidgetState.selected) ? FontWeight.w700 : FontWeight.w600,
                color: states.contains(WidgetState.selected) ? LyfeColors.lime : LyfeColors.muted,
              )),
        ),
        child: NavigationBar(
          selectedIndex: index,
          onDestinationSelected: (i) => context.go(_tabs[i].path),
          destinations: [
            for (final t in _tabs)
              NavigationDestination(
                icon: Icon(t.icon, color: LyfeColors.muted),
                selectedIcon: Icon(t.active, color: LyfeColors.lime),
                label: t.label,
              ),
          ],
        ),
      ),
    );
  }
}
