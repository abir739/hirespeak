import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/constants/app_strings.dart';
import '../../../core/services/firebase/auth_providers.dart';
import '../../../core/widgets/language_selector.dart';
import '../../../data/models/practice_language.dart';
import '../../../data/data_providers.dart';
import '../../../data/models/user_settings.dart';

class OnboardingScreen extends ConsumerStatefulWidget {
  const OnboardingScreen({super.key});

  @override
  ConsumerState<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends ConsumerState<OnboardingScreen> {
  Set<PracticeLanguage>? _selectedLanguages;
  int? _selectedReminderMinutes;

  @override
  void initState() {
    super.initState();
    // Delay reading providers until build to keep things predictable.
  }

  @override
  Widget build(BuildContext context) {
    final settings = ref.watch(settingsProvider).value ?? UserSettings.initial;
    final selectedLanguages = _selectedLanguages ?? settings.practiceLanguages;
    final selectedReminderMinutes = _selectedReminderMinutes ?? settings.reminderTimeMinutes;

    String formatReminder(int minutes) {
      final h = minutes ~/ 60;
      final m = minutes % 60;
      final hh = h.toString().padLeft(2, '0');
      final mm = m.toString().padLeft(2, '0');
      return '$hh:$mm';
    }

    return Scaffold(
      appBar: AppBar(
        title: const Text(AppStrings.appName),
      ),
      body: Padding(
        padding: const EdgeInsets.all(16),
        child: ListView(
          children: [
            Text('Welcome', style: Theme.of(context).textTheme.headlineSmall),
            const SizedBox(height: 8),
            Text(
              'Practise job interview questions out loud, in English and French.',
              style: Theme.of(context).textTheme.bodyMedium,
            ),
            const SizedBox(height: 20),
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Languages to practise', style: Theme.of(context).textTheme.titleMedium),
                    const SizedBox(height: 10),
                    LanguageSelector(
                      selected: selectedLanguages,
                      onChanged: (v) => setState(() => _selectedLanguages = v),
                    ),
                    const SizedBox(height: 16),
                    Text('Daily reminder time (optional)', style: Theme.of(context).textTheme.titleMedium),
                    const SizedBox(height: 10),
                    FilledButton.tonalIcon(
                      onPressed: () async {
                        final minutes = selectedReminderMinutes;
                        final initial = minutes == null
                            ? const TimeOfDay(hour: 18, minute: 0)
                            : TimeOfDay(hour: minutes ~/ 60, minute: minutes % 60);

                        final picked = await showTimePicker(
                          context: context,
                          initialTime: initial,
                        );
                        if (picked == null) return;

                        final newMinutes = picked.hour * 60 + picked.minute;
                        setState(() => _selectedReminderMinutes = newMinutes);
                      },
                      icon: const Icon(Icons.alarm),
                      label: Text(
                        selectedReminderMinutes == null ? 'Set time' : 'Set: ${formatReminder(selectedReminderMinutes)}',
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      'We’ll use this later to send reminders. For now it just stores your preference.',
                      style: Theme.of(context).textTheme.bodySmall?.copyWith(color: Colors.black54),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 20),
            FilledButton.icon(
              onPressed: () async {
                      await ref.read(settingsActionsProvider).update(
                            (s) => s.copyWith(
                              practiceLanguages: selectedLanguages,
                              reminderTimeMinutes: () => selectedReminderMinutes,
                              onboardingCompleted: true,
                            ),
                          );
                      if (!context.mounted) return;
                      context.go('/home');
                    },
              icon: const Icon(Icons.check_circle_outline),
              label: const Text('Continue'),
            ),
            if (ref.watch(firebaseReadyProvider)) ...[
              const SizedBox(height: 4),
              TextButton(
                onPressed: () => context.push('/auth/login'),
                child: const Text('Already use HireSpeak on another device? Sign in'),
              ),
            ],
            const SizedBox(height: 10),
            Text(
              'Tip: consistent practice beats cramming.',
              style: Theme.of(context).textTheme.bodySmall?.copyWith(color: Colors.black54),
            ),
          ],
        ),
      ),
    );
  }
}

