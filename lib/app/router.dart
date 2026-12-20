// Navigation: which screen shows for which address, and login protection.
import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:go_router/go_router.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../features/admin/admin_screen.dart';
import '../features/auth/auth_screen.dart';
import '../features/coach/coach_screen.dart';
import '../features/insights/insights_screen.dart';
import '../features/log/log_screen.dart';
import '../features/focus/focus_screen.dart';
import '../features/goals/goals_screen.dart';
import '../features/maintenance/maintenance_screen.dart';
import '../features/notes/quick_notes_screen.dart';
import '../features/nutrients/nutrients_screen.dart';
import '../features/onboarding/basics_screen.dart';
import '../features/onboarding/health_screen.dart';
import '../features/onboarding/plan_screen.dart';
import '../features/onboarding/privacy_screen.dart';
import '../features/onboarding/your_day_screen.dart';
import '../features/rhythm/rhythm_screen.dart';
import '../features/settings/settings_screen.dart';
import '../features/shell/app_shell.dart';
import '../features/start/start_screen.dart';
import '../features/today/today_screen.dart';
import '../features/welcome/welcome_screen.dart';

/// Tells the router to re-check redirects whenever the user logs in or out.
class _AuthRefresh extends ChangeNotifier {
  _AuthRefresh() {
    _sub = Supabase.instance.client.auth.onAuthStateChange.listen((_) => notifyListeners());
  }

  late final StreamSubscription<AuthState> _sub;

  @override
  void dispose() {
    _sub.cancel();
    super.dispose();
  }
}

const _publicRoutes = {'/welcome', '/auth'};

// Created the first time it's used (after Supabase is initialised in main.dart).
final appRouter = GoRouter(
  initialLocation: '/welcome',
  refreshListenable: _AuthRefresh(),
  redirect: (context, state) {
    final loggedIn = Supabase.instance.client.auth.currentSession != null;
    final goingTo = state.matchedLocation;

    // Not logged in? Only the public screens are allowed.
    if (!loggedIn && !_publicRoutes.contains(goingTo)) return '/welcome';
    // Logged in but on welcome/login? Check whether onboarding is done.
    if (loggedIn && _publicRoutes.contains(goingTo)) return '/start';
    return null; // no redirect
  },
  routes: [
    GoRoute(path: '/welcome', builder: (context, state) => const WelcomeScreen()),
    GoRoute(
      path: '/auth',
      builder: (context, state) =>
          AuthScreen(startInLogin: state.uri.queryParameters['mode'] == 'login'),
    ),
    GoRoute(path: '/start', builder: (context, state) => const StartScreen()),
    GoRoute(path: '/onboarding/basics', builder: (context, state) => const BasicsScreen()),
    GoRoute(path: '/onboarding/day', builder: (context, state) => const YourDayScreen()),
    GoRoute(path: '/onboarding/health', builder: (context, state) => const HealthScreen()),
    GoRoute(path: '/onboarding/privacy', builder: (context, state) => const PrivacyScreen()),
    GoRoute(path: '/onboarding/plan', builder: (context, state) => const PlanScreen()),
    GoRoute(path: '/settings', builder: (context, state) => const SettingsScreen()),
    GoRoute(path: '/admin', builder: (context, state) => const AdminScreen()),
    GoRoute(path: '/focus', builder: (context, state) => const FocusScreen()),
    GoRoute(path: '/goals', builder: (context, state) => const GoalsScreen()),
    GoRoute(path: '/maintenance', builder: (context, state) => const MaintenanceScreen()),
    GoRoute(path: '/nutrients', builder: (context, state) => const NutrientsScreen()),
    GoRoute(path: '/insights', builder: (context, state) => const InsightsScreen()),
    // Main app: these four share the bottom menu.
    ShellRoute(
      builder: (context, state, child) =>
          AppShell(location: state.matchedLocation, child: child),
      routes: [
        GoRoute(path: '/today', builder: (context, state) => const TodayScreen()),
        GoRoute(path: '/log', builder: (context, state) => const LogScreen()),
        GoRoute(path: '/log/notes', builder: (context, state) => const QuickNotesScreen()),
        GoRoute(path: '/rhythm', builder: (context, state) => const RhythmScreen()),
        GoRoute(path: '/coach', builder: (context, state) => const CoachScreen()),
      ],
    ),
  ],
);
