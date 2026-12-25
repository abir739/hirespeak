import 'dart:async';

import 'package:speech_to_text/speech_to_text.dart';

import '../../data/models/practice_language.dart';
import 'speech_engine.dart';

/// Web: the browser's own speech recognition, live while the user speaks.
/// In Chrome, the browser sends the audio to Google to recognize it.
SpeechEngine createSpeechEngine() => BrowserSpeechEngine();

class BrowserSpeechEngine implements SpeechEngine {
  final SpeechToText _speech = SpeechToText();
  final StreamController<String> _live = StreamController.broadcast();
  bool _initialized = false;

  /// Final text of earlier recognition rounds; browsers end a round after a
  /// short silence, and the engine restarts listening to continue.
  String _committed = '';
  String _current = '';
  bool _active = false;
  PracticeLanguage _language = PracticeLanguage.en;

  @override
  SpeechModel? get model => null;

  @override
  bool get hasLiveText => true;

  @override
  Stream<String> get liveText => _live.stream;

  String get _text => [_committed, _current].where((t) => t.isNotEmpty).join(' ');

  @override
  Future<void> begin(PracticeLanguage language) async {
    _committed = '';
    _current = '';
    _language = language;
    if (!_initialized) {
      _initialized = await _speech.initialize(onStatus: _onStatus, onError: (_) {});
      if (!_initialized) {
        throw const TranscriptionException('Speech recognition is not available in this browser. Try Chrome.');
      }
    }
    _active = true;
    await _listen();
  }

  Future<void> _listen() {
    return _speech.listen(
      localeId: _language.speechLocaleId,
      listenOptions: SpeechListenOptions(listenMode: ListenMode.dictation, partialResults: true),
      onResult: (result) {
        _current = result.recognizedWords;
        _live.add(_text);
      },
    );
  }

  void _onStatus(String status) {
    // The browser stopped after a silence: keep the text and listen again.
    if (_active && (status == SpeechToText.doneStatus || status == SpeechToText.notListeningStatus)) {
      _committed = _text;
      _current = '';
      unawaited(_listen());
    }
  }

  @override
  Future<String> finish({
    required PracticeLanguage language,
    String? audioPath,
    void Function(int percent)? onProgress,
  }) async {
    _active = false;
    await _speech.stop();
    // The last result can arrive just after stopping.
    await Future<void>.delayed(const Duration(milliseconds: 300));
    return _text.trim();
  }

  @override
  Future<void> cancel() async {
    _active = false;
    await _speech.cancel();
  }
}
