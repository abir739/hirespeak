import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/services/firebase/auth_providers.dart';
import '../../../core/widgets/language_selector.dart';
import '../../../data/data_providers.dart';
import '../../../data/models/user_settings.dart';
import '../../practice/ui/widgets/speech_model_card.dart';

class ProfileScreen extends ConsumerWidget {
  const ProfileScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final settings = ref.watch(settingsProvider).value ?? UserSettings.initial;
    final actions = ref.read(settingsActionsProvider);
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
            const SpeechModelCard(allowDelete: true),
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Preferences', style: Theme.of(context).textTheme.titleMedium),
                    const SizedBox(height: 10),
                    Text('Languages to practise', style: Theme.of(context).textTheme.bodyMedium),
                    const SizedBox(height: 8),
                    LanguageSelector(
                      selected: settings.practiceLanguages,
                      onChanged: (v) => actions.update((s) => s.copyWith(practiceLanguages: v)),
                    ),
                    const SizedBox(height: 12),
                    Text('Daily reminder time (optional)', style: Theme.of(context).textTheme.titleMedium),
                    const SizedBox(height: 10),
                    FilledButton.tonalIcon(
                      onPressed: () async {
                        final minutes = settings.reminderTimeMinutes;
                        final initial = minutes == null
                            ? const TimeOfDay(hour: 18, minute: 0)
                            : TimeOfDay(hour: minutes ~/ 60, minute: minutes % 60);

                        final picked = await showTimePicker(
                          context: context,
                          initialTime: initial,
                        );
                        if (picked == null) return;

                        final newMinutes = picked.hour * 60 + picked.minute;
                        await actions.update((s) => s.copyWith(reminderTimeMinutes: () => newMinutes));
                      },
                      icon: const Icon(Icons.alarm),
                      label: Text(
                        settings.reminderTimeMinutes == null
                            ? 'Set time'
                            : 'Set: ${formatReminder(settings.reminderTimeMinutes!)}',
                      ),
                    ),
                    const SizedBox(height: 8),
                    if (settings.reminderTimeMinutes != null)
                      TextButton.icon(
                        onPressed: () => actions.update((s) => s.copyWith(reminderTimeMinutes: () => null)),
                        icon: const Icon(Icons.clear),
                        label: const Text('Clear'),
                      ),
                    const SizedBox(height: 6),
                    FilledButton.tonalIcon(
                      onPressed: () => _confirmDeleteHistory(context, ref),
                      icon: const Icon(Icons.delete_outline),
                      label: const Text('Delete practice history'),
                    ),
                  ],
                ),
              ),
            ),
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Sync across devices', style: Theme.of(context).textTheme.titleMedium),
                    const _SyncStatusTile(),
                    if (!firebaseReady)
                      Text(
                        'Sync is not available in this version of the app.',
                        style: Theme.of(context).textTheme.bodySmall,
                      )
                    else if (authUser == null) ...[
                      Text(
                        'Optional. With an account, your sessions, settings and questions '
                        'follow you to your other devices.',
                        style: Theme.of(context).textTheme.bodySmall,
                      ),
                      const SizedBox(height: 12),
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: [
                          FilledButton.icon(
                            onPressed: () => context.push('/auth/login'),
                            icon: const Icon(Icons.login),
                            label: const Text('Sign in'),
                          ),
                          OutlinedButton(
                            onPressed: () => context.push('/auth/register'),
                            child: const Text('Create account'),
                          ),
                        ],
                      ),
                    ] else ...[
                      if (authUser.email != null) Text('Signed in as ${authUser.email}'),
                      const SizedBox(height: 12),
                      OutlinedButton.icon(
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

  Future<void> _confirmDeleteHistory(BuildContext context, WidgetRef ref) async {
    final signedIn = ref.read(currentUidProvider) != null;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Delete practice history?'),
        content: Text(
          signedIn
              ? 'All your sessions will be deleted on every device and in the cloud, '
                  'with the recordings on this device. This cannot be undone.'
              : 'All sessions and recordings on this device will be deleted. This cannot be undone.',
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Cancel')),
          FilledButton(onPressed: () => Navigator.pop(context, true), child: const Text('Delete')),
        ],
      ),
    );
    if (confirmed == true) await ref.read(sessionActionsProvider).deleteAll();
  }
}

/// Where the data lives and whether the last sync worked.
class _SyncStatusTile extends ConsumerWidget {
  const _SyncStatusTile();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final sync = ref.watch(syncControllerProvider);
    final (icon, text) = switch (sync.status) {
      SyncStatus.offline => (Icons.phone_android, 'Saved on this device only.'),
      SyncStatus.syncing => (Icons.sync, 'Syncing…'),
      SyncStatus.idle => (
          Icons.cloud_done_outlined,
          sync.lastSyncedAt == null ? 'Synced' : 'Synced at ${TimeOfDay.fromDateTime(sync.lastSyncedAt!).format(context)}',
        ),
      SyncStatus.error => (Icons.cloud_off, 'Last sync failed. Your data is safe on this device.'),
    };

    return ListTile(
      contentPadding: EdgeInsets.zero,
      leading: Icon(icon),
      title: Text(text),
      trailing: sync.status == SyncStatus.offline
          ? null
          : IconButton(
              tooltip: 'Sync now',
              icon: const Icon(Icons.refresh),
              onPressed: () => ref.read(syncControllerProvider.notifier).sync(),
            ),
    );
  }
}
