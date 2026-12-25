import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:just_audio/just_audio.dart';

/// Plays back a recorded answer: a file on Android, a blob URL on the web.
class AnswerPlayer extends StatefulWidget {
  const AnswerPlayer({super.key, required this.path});

  final String path;

  @override
  State<AnswerPlayer> createState() => _AnswerPlayerState();
}

class _AnswerPlayerState extends State<AnswerPlayer> {
  final AudioPlayer _player = AudioPlayer();
  bool _failed = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void didUpdateWidget(AnswerPlayer old) {
    super.didUpdateWidget(old);
    if (old.path != widget.path) _load();
  }

  Future<void> _load() async {
    try {
      if (kIsWeb) {
        await _player.setUrl(widget.path);
      } else {
        await _player.setFilePath(widget.path);
      }
      if (mounted) setState(() => _failed = false);
    } catch (e) {
      debugPrint('Could not load recording: $e');
      if (mounted) setState(() => _failed = true);
    }
  }

  @override
  void dispose() {
    _player.dispose();
    super.dispose();
  }

  Future<void> _toggle(PlayerState s) async {
    if (s.processingState == ProcessingState.completed) {
      await _player.seek(Duration.zero);
      await _player.play();
    } else if (s.playing) {
      await _player.pause();
    } else {
      await _player.play();
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_failed) {
      return const ListTile(
        leading: Icon(Icons.error_outline),
        title: Text('This recording can no longer be played.'),
      );
    }
    return StreamBuilder<PlayerState>(
      stream: _player.playerStateStream,
      builder: (context, snapshot) {
        final s = snapshot.data;
        final playing = s != null && s.playing && s.processingState != ProcessingState.completed;
        return Row(
          children: [
            IconButton.filledTonal(
              tooltip: playing ? 'Pause' : 'Play your answer',
              onPressed: s == null ? null : () => _toggle(s),
              icon: Icon(playing ? Icons.pause : Icons.play_arrow),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: StreamBuilder<Duration>(
                stream: _player.positionStream,
                builder: (context, posSnap) {
                  final total = _player.duration ?? Duration.zero;
                  final pos = posSnap.data ?? Duration.zero;
                  final max = total.inMilliseconds.toDouble();
                  return Row(
                    children: [
                      Expanded(
                        child: Slider(
                          value: max == 0 ? 0 : pos.inMilliseconds.clamp(0, max).toDouble(),
                          max: max == 0 ? 1 : max,
                          onChanged: max == 0 ? null : (v) => _player.seek(Duration(milliseconds: v.round())),
                        ),
                      ),
                      Text('${formatClock(pos)} / ${formatClock(total)}'),
                    ],
                  );
                },
              ),
            ),
          ],
        );
      },
    );
  }
}

/// Formats a duration as m:ss.
String formatClock(Duration d) {
  final seconds = d.inSeconds;
  return '${seconds ~/ 60}:${(seconds % 60).toString().padLeft(2, '0')}';
}
