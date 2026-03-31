import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../features/home/ui/home_screen.dart';
import '../../features/library/ui/library_screen.dart';
import '../../features/practice/ui/feedback_screen.dart';
import '../../features/practice/ui/practice_screen.dart';
import '../../features/practice/ui/practice_session_screen.dart';
import '../../features/profile/ui/profile_screen.dart';
import '../../features/progress/ui/progress_screen.dart';
import '../../features/onboarding/ui/onboarding_screen.dart';
import '../../features/shell/ui/app_shell.dart';
import '../../features/onboarding/logic/onboarding_provider.dart';

final routerProvider = Provider<GoRouter>((ref) {
  final onboardingCompleted = ref.watch(onboardingCompletedProvider);

  return GoRouter(
    initialLocation: '/home',
    redirect: (context, state) {
      final completed = onboardingCompleted.maybeWhen(
        data: (v) => v,
        orElse: () => null,
      );

      if (completed == null) return null; // still loading

      final loc = state.uri.path;
      final isOnboarding = loc == '/onboarding';

      if (!completed && !isOnboarding) return '/onboarding';
      if (completed && isOnboarding) return '/home';
      return null;
    },
    routes: [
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

