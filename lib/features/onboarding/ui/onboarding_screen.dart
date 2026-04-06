import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../core/constants/app_strings.dart';
import '../../practice/logic/question_library_provider.dart';
import '../../progress/logic/progress_provider.dart';
import '../logic/onboarding_provider.dart';

class OnboardingScreen extends ConsumerStatefulWidget {
  const OnboardingScreen({super.key});

  @override
  ConsumerState<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends ConsumerState<OnboardingScreen> {
  String? _selectedRole;
  int? _selectedReminderMinutes;

  @override
  void initState() {
    super.initState();
    // Delay reading providers until build to keep things predictable.
  }

  @override
  Widget build(BuildContext context) {
    final library = ref.watch(questionLibraryProvider);
    final progress = ref.watch(progressProvider);

    final roles = library.allRoles.toList()..sort();
    final initialRole = _selectedRole ?? (roles.contains(progress.targetRole) ? progress.targetRole : (roles.isEmpty ? null : roles.first));
    final selectedRole = _selectedRole ?? initialRole;
    final selectedReminderMinutes = _selectedReminderMinutes ?? progress.reminderTimeMinutes;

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
              'A 5-minute daily routine to help you succeed in job interviews.',
              style: Theme.of(context).textTheme.bodyMedium,
            ),
            const SizedBox(height: 20),
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Your target role', style: Theme.of(context).textTheme.titleMedium),
                    const SizedBox(height: 10),
                    DropdownButtonFormField<String>(
                      initialValue: selectedRole,
                      decoration: const InputDecoration(labelText: 'Role'),
                      items: [
                        for (final r in roles) DropdownMenuItem(value: r, child: Text(r)),
                      ],
                      onChanged: (v) {
                        setState(() => _selectedRole = v);
                      },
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
              onPressed: selectedRole == null
                  ? null
                  : () async {
                      final prefs = await SharedPreferences.getInstance();
                      await ref.read(progressProvider.notifier).setTargetRole(selectedRole);
                      if (selectedReminderMinutes != null) {
                        await ref
                            .read(progressProvider.notifier)
                            .setReminderTimeMinutes(selectedReminderMinutes);
                      }
                      await prefs.setBool(onboardingCompletedKey, true);
                      // Ensure router redirect sees the updated flag immediately.
                      ref.invalidate(onboardingCompletedProvider);
                      if (!context.mounted) return;
                      context.go('/home');
                    },
              icon: const Icon(Icons.check_circle_outline),
              label: const Text('Continue'),
            ),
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

