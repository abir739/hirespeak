import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:speech_to_text/speech_to_text.dart';

import '../../../core/constants/app_colors.dart';
import '../logic/practice_controller.dart';
import '../logic/question_library_provider.dart';

final speechToTextProvider = Provider<SpeechToText>((ref) {
  final stt = SpeechToText();
  ref.onDispose(() => stt.stop());
  return stt;
});

class PracticeSessionScreen extends ConsumerStatefulWidget {
  const PracticeSessionScreen({super.key, required this.questionId});

  final String questionId;

  @override
  ConsumerState<PracticeSessionScreen> createState() => _PracticeSessionScreenState();
}

class _PracticeSessionScreenState extends ConsumerState<PracticeSessionScreen> {
  late final TextEditingController _controller;
  bool _available = false;
  String? _speechError;
  String _status = 'Ready';

  static const int _sessionDurationSec = 5 * 60;
  Timer? _countdownTimer;
  int _remainingSec = _sessionDurationSec;
  bool _isAutoFinishing = false;

  @override
  void initState() {
    super.initState();
    _controller = TextEditingController();
    _initSpeech();
  }

  Future<void> _initSpeech() async {
    final stt = ref.read(speechToTextProvider);
    try {
      final ok = await stt.initialize(
        onError: (error) {
          if (mounted) {
            setState(() {
              _speechError = error.errorMsg;
              _status = 'Error: ${error.errorMsg}';
            });
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(content: Text('STT Error: ${error.errorMsg}')),
            );
          }
        },
        onStatus: (status) {
          if (mounted) setState(() => _status = status);
        },
      );

      if (mounted) {
        setState(() => _available = ok);
        if (!ok) {
          _speechError = 'Speech-to-text not available on this device';
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('Microphone permission denied or not supported'),
              backgroundColor: Colors.red,
            ),
          );
        }
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _available = false;
          _speechError = e.toString();
        });
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Init failed: $e')),
        );
      }
    }
  }

  @override
  void dispose() {
    _countdownTimer?.cancel();
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final q = ref.watch(questionLibraryProvider).byId(widget.questionId);
    final ctrl = ref.watch(practiceControllerProvider(widget.questionId));
    final notifier = ref.read(practiceControllerProvider(widget.questionId).notifier);

    // Live sync of transcript (works while listening too)
    if (_controller.text != ctrl.transcript) {
      _controller.text = ctrl.transcript;
      _controller.selection = TextSelection.fromPosition(
        TextPosition(offset: _controller.text.length),
      );
    }

    return Scaffold(
      appBar: AppBar(title: const Text('Practice session')),
      body: Padding(
        padding: const EdgeInsets.all(16),
        child: ListView(
          children: [
            Text('Question', style: Theme.of(context).textTheme.titleMedium),
            const SizedBox(height: 8),
            Text(q.text, style: Theme.of(context).textTheme.titleLarge),
            const SizedBox(height: 12),

            // Model answer card
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Model answer', style: Theme.of(context).textTheme.titleMedium),
                    const SizedBox(height: 8),
                    Text(q.modelAnswer),
                    const SizedBox(height: 12),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: q.keywords.take(8).map((kw) {
                        return Chip(
                          label: Text(kw),
                          side: const BorderSide(color: Colors.grey),
                          backgroundColor: Colors.white,
                        );
                      }).toList(),
                    ),
                  ],
                ),
              ),
            ),

            const SizedBox(height: 20),
            Text('Your answer', style: Theme.of(context).textTheme.titleMedium),
            const SizedBox(height: 8),

            TextField(
              controller: _controller,
              minLines: 5,
              maxLines: 10,
              decoration: InputDecoration(
                hintText: 'Tap mic and speak, or type here…',
                border: const OutlineInputBorder(),
                helperText: _speechError ?? _status,
              ),
              onChanged: notifier.setTranscript,
            ),

            const SizedBox(height: 12),

            // Record / Stop button
            Row(
              children: [
                Expanded(
                  child: FilledButton.icon(
                    onPressed: _available
                        ? () => _toggleListening(notifier)
                        : null,
                    icon: Icon(
                      ctrl.isListening ? Icons.stop : Icons.mic,
                      color: Colors.white,
                    ),
                    label: Text(
                      ctrl.isListening ? 'Stop recording' : 'Record',
                      style: const TextStyle(fontSize: 16),
                    ),
                    style: FilledButton.styleFrom(
                      backgroundColor: ctrl.isListening ? Colors.red : AppColors.primary,
                    ),
                  ),
                ),
                const SizedBox(width: 12),

                // Finish button
                Expanded(
                  child: FilledButton.tonalIcon(
                    onPressed: (!ctrl.isListening && ctrl.transcript.trim().isNotEmpty)
                        ? () {
                            _cancelCountdown();
                            _finish(context, notifier);
                          }
                        : null,
                    icon: const Icon(Icons.check),
                    label: const Text('Finish'),
                  ),
                ),
              ],
            ),

            const SizedBox(height: 12),

            if (ctrl.isListening)
              Text(
                'Time left: ${_formatRemaining(_remainingSec)}',
                style: Theme.of(context)
                    .textTheme
                    .titleMedium
                    ?.copyWith(color: AppColors.primary),
                textAlign: TextAlign.center,
              )
            else
              Text(
                'Goal: 2–5 minutes. Focus on structure (context → action → result).',
                style: Theme.of(context)
                    .textTheme
                    .bodyMedium
                    ?.copyWith(color: AppColors.textMuted),
                textAlign: TextAlign.center,
              ),
          ],
        ),
      ),
    );
  }

  Future<void> _toggleListening(PracticeController notifier) async {
    final stt = ref.read(speechToTextProvider);
    final state = ref.read(practiceControllerProvider(widget.questionId));

    if (state.isListening) {
      _cancelCountdown();
      await stt.stop();
      notifier.setListening(false);
      return;
    }

    // Start recording
    notifier.setListening(true);
    _startCountdown(notifier);

    try {
      await stt.listen(
        listenOptions: SpeechListenOptions(
          listenMode: ListenMode.dictation,
          partialResults: true,
          cancelOnError: true,
        ),
        onResult: (result) {
          notifier.setTranscript(result.recognizedWords);
        },
      );
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Failed to start listening: $e')),
        );
      }
      notifier.setListening(false);
      _cancelCountdown();
    }
  }

  void _startCountdown(PracticeController notifier) {
    _countdownTimer?.cancel();
    _isAutoFinishing = false;
    setState(() => _remainingSec = _sessionDurationSec);

    _countdownTimer = Timer.periodic(const Duration(seconds: 1), (timer) async {
      if (!mounted) {
        timer.cancel();
        return;
      }
      setState(() => _remainingSec--);

      if (_remainingSec <= 0) {
        timer.cancel();
        await _autoFinish(notifier);
      }
    });
  }

  void _cancelCountdown() {
    _countdownTimer?.cancel();
    _countdownTimer = null;
    if (mounted) setState(() => _remainingSec = _sessionDurationSec);
  }

  Future<void> _autoFinish(PracticeController notifier) async {
    if (_isAutoFinishing) return;
    _isAutoFinishing = true;

    final stt = ref.read(speechToTextProvider);
    try {
      await stt.stop();
    } catch (_) {}

    notifier.setListening(false);
    if (mounted) _finish(context, notifier);
  }

  String _formatRemaining(int seconds) {
    final s = seconds.clamp(0, _sessionDurationSec);
    final mm = s ~/ 60;
    final ss = s % 60;
    return '${mm.toString().padLeft(2, '0')}:${ss.toString().padLeft(2, '0')}';
  }

  void _finish(BuildContext context, PracticeController notifier) {
    final result = notifier.buildResultAndPersist();
    context.push('/practice/feedback/${result.sessionId}');
  }
}