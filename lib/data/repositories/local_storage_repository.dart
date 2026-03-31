import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import '../models/session_result.dart';
import '../models/user_progress.dart';

class LocalStorageRepository {
  static const _progressKey = 'userProgress';
  static const _sessionsKey = 'sessions';

  Future<UserProgress> loadProgress() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_progressKey);
    if (raw == null) return UserProgress.initial();
    final map = jsonDecode(raw) as Map<String, Object?>;
    return UserProgress.fromJson(map);
  }

  Future<void> saveProgress(UserProgress progress) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_progressKey, jsonEncode(progress.toJson()));
  }

  Future<List<SessionResult>> loadSessions() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_sessionsKey);
    if (raw == null) return const [];
    final list = (jsonDecode(raw) as List).cast<Object?>();
    return list.map((e) => SessionResult.fromJson((e as Map).cast<String, Object?>())).toList();
  }

  Future<void> addSession(SessionResult session) async {
    final sessions = await loadSessions();
    final next = [session, ...sessions].take(50).toList(); // keep last 50
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_sessionsKey, jsonEncode(next.map((s) => s.toJson()).toList()));
  }

  Future<void> resetAll() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_progressKey);
    await prefs.remove(_sessionsKey);
  }
}

