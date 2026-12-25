import 'package:flutter_test/flutter_test.dart';
import 'package:hirespeak/data/local/app_database.dart';
import 'package:hirespeak/data/models/practice_language.dart';
import 'package:hirespeak/data/models/session_result.dart';
import 'package:hirespeak/data/models/user_settings.dart';
import 'package:hirespeak/data/remote/remote_store.dart';
import 'package:hirespeak/data/sync/sync_service.dart';

import '../helpers/test_data.dart';

class FakeRemoteStore implements RemoteStore {
  final Map<String, Map<String, SessionResult>> sessions = {};
  final Map<String, TimestampedSettings> settings = {};
  int upsertCalls = 0;
  bool failNextFetch = false;

  @override
  Future<List<SessionResult>> fetchSessions(String uid) async {
    if (failNextFetch) {
      failNextFetch = false;
      throw Exception('network down');
    }
    return sessions[uid]?.values.toList() ?? [];
  }

  @override
  Future<void> upsertSessions(String uid, List<SessionResult> list) async {
    upsertCalls++;
    final store = sessions.putIfAbsent(uid, () => {});
    for (final s in list) {
      store[s.sessionId] = s;
    }
  }

  @override
  Future<void> deleteAllSessions(String uid) async => sessions.remove(uid);

  @override
  Future<TimestampedSettings?> fetchSettings(String uid) async => settings[uid];

  @override
  Future<void> saveSettings(String uid, TimestampedSettings value) async => settings[uid] = value;
}

const uid = 'user-1';
const french = UserSettings(practiceLanguages: {PracticeLanguage.fr}, onboardingCompleted: true);

void main() {
  late AppDatabase phone;
  late AppDatabase laptop;
  late FakeRemoteStore cloud;

  SyncService serviceFor(AppDatabase db) => SyncService(
        local: db,
        remote: cloud,
        clock: () => DateTime.fromMillisecondsSinceEpoch(1000),
      );

  setUp(() {
    phone = memoryDatabase();
    laptop = memoryDatabase();
    cloud = FakeRemoteStore();
  });

  tearDown(() async {
    await phone.close();
    await laptop.close();
  });

  group('sessions', () {
    test('local sessions are pushed and marked synced', () async {
      await phone.insertSession(session('a'));

      await serviceFor(phone).sync(uid);

      expect(cloud.sessions[uid]!.keys, ['a']);
      expect(await phone.unsyncedSessions(), isEmpty);
    });

    test('two devices end up with the union of their sessions', () async {
      await phone.insertSession(session('from_phone'));
      await laptop.insertSession(session('from_laptop'));

      await serviceFor(phone).sync(uid);
      await serviceFor(laptop).sync(uid);
      await serviceFor(phone).sync(uid);

      final phoneIds = (await phone.allSessions()).map((s) => s.sessionId);
      final laptopIds = (await laptop.allSessions()).map((s) => s.sessionId);
      expect(phoneIds, unorderedEquals(['from_phone', 'from_laptop']));
      expect(laptopIds, unorderedEquals(['from_phone', 'from_laptop']));
    });

    test('syncing again pushes nothing new', () async {
      await phone.insertSession(session('a'));
      await serviceFor(phone).sync(uid);
      await serviceFor(phone).sync(uid);

      expect(cloud.upsertCalls, 1);
    });

    test('a sync interrupted after pushing is finished by the next one', () async {
      await laptop.insertSession(session('remote'));
      await serviceFor(laptop).sync(uid);
      await phone.insertSession(session('local'));

      cloud.failNextFetch = true;
      await expectLater(serviceFor(phone).sync(uid), throwsException);
      await serviceFor(phone).sync(uid);

      expect((await phone.allSessions()).map((s) => s.sessionId), unorderedEquals(['local', 'remote']));
      expect(cloud.sessions[uid]!.keys, unorderedEquals(['local', 'remote']));
    });

    test('deleteAllSessions clears the device and the cloud', () async {
      await phone.insertSession(session('a'));
      await serviceFor(phone).sync(uid);

      await serviceFor(phone).deleteAllSessions(uid);

      expect(await phone.allSessions(), isEmpty);
      expect(cloud.sessions[uid], isNull);
    });
  });

  group('settings (last write wins)', () {
    test('local settings are uploaded when the cloud has none', () async {
      await phone.writeSettings(const TimestampedSettings(french, 10));

      await serviceFor(phone).sync(uid);

      expect(cloud.settings[uid]!.settings, french);
    });

    test('newer cloud settings replace older local ones', () async {
      await phone.writeSettings(const TimestampedSettings(UserSettings.initial, 10));
      cloud.settings[uid] = const TimestampedSettings(french, 20);

      await serviceFor(phone).sync(uid);

      expect((await phone.readSettings())!.settings, french);
    });

    test('newer local settings replace older cloud ones', () async {
      await phone.writeSettings(const TimestampedSettings(french, 30));
      cloud.settings[uid] = const TimestampedSettings(UserSettings.initial, 20);

      await serviceFor(phone).sync(uid);

      expect(cloud.settings[uid]!.settings, french);
    });

    test('a new device without settings takes the cloud ones', () async {
      cloud.settings[uid] = const TimestampedSettings(french, 20);

      await serviceFor(laptop).sync(uid);

      expect((await laptop.readSettings())!.settings, french);
    });
  });
}
