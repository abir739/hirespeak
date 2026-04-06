import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/services/firebase/auth_providers.dart';
import '../../progress/logic/progress_provider.dart';

class ProfileScreen extends ConsumerWidget {
  const ProfileScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final progress = ref.watch(progressProvider);
    final firebaseReady = ref.watch(firebaseReadyProvider);
    final authUser = ref.watch(authUserStreamProvider).maybeWhen(
          data: (u) => u,
          orElse: () => null,
        );

    String formatReminder(int minutes) {
      final h = minutes ~/ 60;
      final m = minutes % 60;
      final hh = h.toString().padLeft(2, '0');
      final mm = m.toString().padLeft(2, '0');
      return '$hh:$mm';
    }

    return Scaffold(
      appBar: AppBar(title: const Text('Profile')),
      body: Padding(
        padding: const EdgeInsets.all(16),
        child: ListView(
          children: [
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Preferences', style: Theme.of(context).textTheme.titleMedium),
                    const SizedBox(height: 10),
                    DropdownButtonFormField<String>(
                      initialValue: progress.targetRole,
                      decoration: const InputDecoration(labelText: 'Target role'),
                      items: const [
                        DropdownMenuItem(value: 'Frontend', child: Text('Frontend')),
                        DropdownMenuItem(value: 'Backend', child: Text('Backend')),
                        DropdownMenuItem(value: 'Mobile', child: Text('Mobile')),
                        DropdownMenuItem(value: 'Full Stack', child: Text('Full Stack')),
                      ],
                      onChanged: (v) {
                        if (v != null) ref.read(progressProvider.notifier).setTargetRole(v);
                      },
                    ),
                    const SizedBox(height: 12),
                    Text('Daily reminder time (optional)', style: Theme.of(context).textTheme.titleMedium),
                    const SizedBox(height: 10),
                    FilledButton.tonalIcon(
                      onPressed: () async {
                        final minutes = progress.reminderTimeMinutes;
                        final initial = minutes == null
                            ? const TimeOfDay(hour: 18, minute: 0)
                            : TimeOfDay(hour: minutes ~/ 60, minute: minutes % 60);

                        final picked = await showTimePicker(
                          context: context,
                          initialTime: initial,
                        );
                        if (picked == null) return;

                        final newMinutes = picked.hour * 60 + picked.minute;
                        await ref
                            .read(progressProvider.notifier)
                            .setReminderTimeMinutes(newMinutes);
                      },
                      icon: const Icon(Icons.alarm),
                      label: Text(
                        progress.reminderTimeMinutes == null
                            ? 'Set time'
                            : 'Set: ${formatReminder(progress.reminderTimeMinutes!)}',
                      ),
                    ),
                    const SizedBox(height: 8),
                    if (progress.reminderTimeMinutes != null)
                      TextButton.icon(
                        onPressed: () => ref.read(progressProvider.notifier).setReminderTimeMinutes(null),
                        icon: const Icon(Icons.clear),
                        label: const Text('Clear'),
                      ),
                    const SizedBox(height: 6),
                    FilledButton.tonalIcon(
                      onPressed: () => ref.read(progressProvider.notifier).resetAll(),
                      icon: const Icon(Icons.restart_alt),
                      label: const Text('Reset local progress'),
                    ),
                    if (firebaseReady && authUser != null) ...[
                      const SizedBox(height: 12),
                      FilledButton.icon(
                        onPressed: () => FirebaseAuth.instance.signOut(),
                        icon: const Icon(Icons.logout),
                        label: const Text('Sign out'),
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

