/// Answer recordings on the web: temporary blob URLs that the browser frees
/// when the page is closed, so playback works only right after recording.
class RecordingFiles {
  const RecordingFiles._();

  static const persistent = false;

  static Future<String> pathFor(String fileName) async => fileName;

  static Future<bool> exists(String path) async => false;

  static Future<void> delete(String path) async {}
}
