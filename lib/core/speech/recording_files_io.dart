import 'dart:io';

import 'package:path_provider/path_provider.dart';

/// Answer recordings on Android: WAV files in the app's private documents
/// folder. They are never synced and never leave the device.
class RecordingFiles {
  const RecordingFiles._();

  /// Recordings are kept on disk; playback after an app restart works.
  static const persistent = true;

  static Directory? _directoryOverride;

  /// Tests point recordings at a temporary folder.
  static set directoryForTesting(Directory? dir) => _directoryOverride = dir;

  static Future<Directory> _directory() async {
    final dir = _directoryOverride ??
        Directory('${(await getApplicationDocumentsDirectory()).path}/recordings');
    return dir.create(recursive: true);
  }

  static Future<String> pathFor(String fileName) async => '${(await _directory()).path}/$fileName';

  static Future<bool> exists(String path) => File(path).exists();

  /// Deletes a recording; a file that is already gone is not an error.
  static Future<void> delete(String path) async {
    try {
      await File(path).delete();
    } on PathNotFoundException {
      // Already deleted.
    }
  }
}
