import 'package:flutter_test/flutter_test.dart';
import 'package:hirespeak/data/local/app_database.dart';
import 'package:hirespeak/data/models/practice_language.dart';
import 'package:hirespeak/data/models/user_settings.dart';

import '../helpers/test_data.dart';

void main() {
  late AppDatabase db;

  setUp(() => db = memoryDatabase());
  tearDown(() => db.close());

  group('sessions', () {
    test('are returned newest first with all fields intact', () async {
      await db.insertSession(session('old', at: DateTime(2027, 1, 1)));
      await db.insertSession(session('new', at: DateTime(2027, 1, 2), score: 85));

      final all = await db.allSessions();

      expect(all.map((s) => s.sessionId), ['new', 'old']);
      expect(all.first.score, 85);
      expect(all.first.coveredKeywords, ['team']);
      expect(all.first.missingKeywords, ['release']);
      expect(all.first.transcript, 'transcript new');
    });

    test('the watch stream emits after an insert', () async {
      final emissions = db.watchSessions().map((list) => list.length);
      expect(emissions, emitsInOrder([0, 1]));

      await pumpEventQueue();
      await db.insertSession(session('a'));
    });

    test('new local sessions are unsynced until marked', () async {
      await db.insertSession(session('a'));
      await db.insertSession(session('b'));
      expect((await db.unsyncedSessions()).map((s) => s.sessionId), unorderedEquals(['a', 'b']));

      await db.markSynced(['a'], syncedAtMs: 1);

      expect((await db.unsyncedSessions()).map((s) => s.sessionId), ['b']);
    });

    test('pulled sessions are stored as synced and never overwrite local ones', () async {
      await db.insertSession(session('shared', score: 40));

      await db.insertSyncedSessions(
        [session('shared', score: 99), session('remote_only')],
        syncedAtMs: 5,
      );

      final all = {for (final s in await db.allSessions()) s.sessionId: s};
      expect(all.keys, unorderedEquals(['shared', 'remote_only']));
      expect(all['shared']!.score, 40);
      expect((await db.unsyncedSessions()).map((s) => s.sessionId), ['shared']);
    });

    test('deleteAllSessions empties the table', () async {
      await db.insertSession(session('a'));
      await db.deleteAllSessions();
      expect(await db.allSessions(), isEmpty);
    });
  });

  group('settings', () {
    test('default to the initial settings before anything is saved', () async {
      expect(await db.readSettings(), isNull);
      expect(await db.watchSettings().first, UserSettings.initial);
    });

    test('are saved with their timestamp and replaced on write', () async {
      const french = UserSettings(practiceLanguages: {PracticeLanguage.fr}, onboardingCompleted: true);
      await db.writeSettings(const TimestampedSettings(UserSettings.initial, 1));
      await db.writeSettings(const TimestampedSettings(french, 2));

      final stored = await db.readSettings();
      expect(stored!.settings, french);
      expect(stored.updatedAtMs, 2);
      expect(await db.watchSettings().first, french);
    });
  });
}
