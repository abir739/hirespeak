import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/services/firebase/auth_providers.dart';
import '../../data/data_providers.dart';
import '../../features/auth/ui/login_screen.dart';
import '../../features/auth/ui/register_screen.dart';
import '../../features/home/ui/home_screen.dart';
import '../../features/library/ui/library_screen.dart';
import '../../features/onboarding/ui/onboarding_screen.dart';
import '../../features/practice/ui/feedback_screen.dart';
import '../../features/practice/ui/practice_screen.dart';
import '../../features/practice/ui/practice_session_screen.dart';
import '../../features/profile/ui/profile_screen.dart';
import '../../features/progress/ui/history_screen.dart';
import '../../features/progress/ui/progress_screen.dart';
import '../../features/shell/ui/app_shell.dart';

final routerProvider = Provider<GoRouter>((ref) {
  final firebaseReady = ref.watch(firebaseReadyProvider);
  final authUser = ref.watch(authUserStreamProvider);
  // Only the onboarding flag matters here: watching all settings would
  // rebuild the router, and reset navigation, on every settings change.
  final completed = ref.watch(settingsProvider.select((s) => s.value?.onboardingCompleted));

  return GoRouter(
    initialLocation: '/home',
    redirect: (context, state) {
      final authResolved = authUser.maybeWhen(
        data: (v) => v,
        orElse: () => null,
      );

      final loc = state.uri.path;
      final isAuthRoute = loc == '/auth/login' || loc == '/auth/register';
      final isOnboarding = loc == '/onboarding';

      // Auth gating only when Firebase is configured.
      if (firebaseReady) {
        if (authUser.isLoading) return null;
        final isLoggedIn = authResolved != null;
        if (!isLoggedIn && !isAuthRoute) return '/auth/login';
        if (isLoggedIn && isAuthRoute) {
          if (completed == null) return null;
          return completed ? '/home' : '/onboarding';
        }
      } else if (isAuthRoute) {
        // If Firebase is not configured, auth screens are not usable.
        return '/onboarding';
      }

      if (completed == null) return null; // still loading onboarding state

      if (!completed && !isOnboarding) return '/onboarding';
      if (completed && isOnboarding) return '/home';
      return null;
    },
    routes: [
      GoRoute(
        path: '/auth/login',
        pageBuilder: (context, state) => const NoTransitionPage(child: LoginScreen()),
      ),
      GoRoute(
        path: '/auth/register',
        pageBuilder: (context, state) => const NoTransitionPage(child: RegisterScreen()),
      ),
      GoRoute(
        path: '/onboarding',
        pageBuilder: (context, state) => const NoTransitionPage(child: OnboardingScreen()),
      ),
      ShellRoute(
        builder: (context, state, child) => AppShell(child: child),
        routes: [
          GoRoute(
            path: '/home',
            pageBuilder: (context, state) => const NoTransitionPage(child: HomeScreen()),
          ),
          GoRoute(
            path: '/practice',
            pageBuilder: (context, state) => const NoTransitionPage(child: PracticeScreen()),
          ),
          GoRoute(
            path: '/practice/session/:questionId',
            builder: (context, state) => PracticeSessionScreen(questionId: state.pathParameters['questionId']!),
          ),
          GoRoute(
            path: '/practice/feedback/:sessionId',
            builder: (context, state) => FeedbackScreen(sessionId: state.pathParameters['sessionId']!),
          ),
          GoRoute(
            path: '/library',
            pageBuilder: (context, state) => const NoTransitionPage(child: LibraryScreen()),
          ),
          GoRoute(
            path: '/progress',
            pageBuilder: (context, state) => const NoTransitionPage(child: ProgressScreen()),
          ),
          GoRoute(
            path: '/progress/history',
            builder: (context, state) => const HistoryScreen(),
          ),
          GoRoute(
            path: '/profile',
            pageBuilder: (context, state) => const NoTransitionPage(child: ProfileScreen()),
          ),
        ],
      ),
    ],
    errorPageBuilder: (context, state) => MaterialPage(
      child: Scaffold(
        appBar: AppBar(title: const Text('HireSpeak')),
        body: Center(child: Text(state.error?.toString() ?? 'Unknown error')),
      ),
    ),
  );
});

