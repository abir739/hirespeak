import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/services/firebase/auth_providers.dart';
import '../../data/data_providers.dart';
import '../../features/auth/ui/login_screen.dart';
import '../../features/auth/ui/register_screen.dart';
import '../../features/home/ui/home_screen.dart';
import '../../features/jobs/ui/job_screen.dart';
import '../../features/jobs/ui/jobs_screen.dart';
import '../../features/jobs/ui/new_job_screen.dart';
import '../../features/library/ui/library_screen.dart';
import '../../features/onboarding/ui/onboarding_screen.dart';
import '../../features/practice/ui/feedback_screen.dart';
import '../../features/practice/ui/practice_screen.dart';
import '../../features/practice/ui/practice_session_screen.dart';
import '../../features/profile/ui/profile_screen.dart';
import '../../features/progress/ui/history_screen.dart';
import '../../features/progress/ui/progress_screen.dart';
import '../../features/shell/ui/app_shell.dart';

/// Where the app sends [location], or null to stay.
///
/// Signing in is optional: it only turns on sync between devices, so the
/// sign-in screens are opened from Profile or onboarding, never forced.
@visibleForTesting
String? appRedirect({required String location, required bool firebaseReady, required bool? onboardingCompleted}) {
  final isAuthRoute = location == '/auth/login' || location == '/auth/register';
  // Without Firebase (the web build for now), there is no account to use.
  if (isAuthRoute) return firebaseReady ? null : '/home';

  if (onboardingCompleted == null) return null; // settings still loading
  final isOnboarding = location == '/onboarding';
  if (!onboardingCompleted && !isOnboarding) return '/onboarding';
  if (onboardingCompleted && isOnboarding) return '/home';
  return null;
}

final routerProvider = Provider<GoRouter>((ref) {
  final firebaseReady = ref.watch(firebaseReadyProvider);
  // Only the onboarding flag matters here: watching all settings would
  // rebuild the router, and reset navigation, on every settings change.
  final completed = ref.watch(settingsProvider.select((s) => s.value?.onboardingCompleted));

  return GoRouter(
    initialLocation: '/home',
    redirect: (context, state) => appRedirect(
      location: state.uri.path,
      firebaseReady: firebaseReady,
      onboardingCompleted: completed,
    ),
    routes: [
      GoRoute(
        path: '/auth/login',
        builder: (context, state) => const LoginScreen(),
      ),
      GoRoute(
        path: '/auth/register',
        builder: (context, state) => const RegisterScreen(),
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
            path: '/jobs',
            builder: (context, state) => const JobsScreen(),
          ),
          GoRoute(
            path: '/jobs/new',
            builder: (context, state) => const NewJobScreen(),
          ),
          GoRoute(
            path: '/jobs/:jobId',
            builder: (context, state) => JobScreen(jobId: state.pathParameters['jobId']!),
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

