import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/foundation.dart';

/// Short sound effects for the games. A sound that can't be played is
/// ignored, so it never stops a game.
abstract class SoundService {
  /// One number of the countdown.
  Future<void> playTick();

  /// The end of the countdown.
  Future<void> playGo();

  Future<void> playCorrect();

  Future<void> playWrong();

  Future<void> dispose();
}

/// Plays the files in assets/sounds/.
class AssetSoundService implements SoundService {
  static const String tick = 'sounds/tick.wav';
  static const String go = 'sounds/go.wav';
  static const String correct = 'sounds/correct.wav';
  static const String wrong = 'sounds/wrong.wav';

  // One player per sound, created the first time it is needed.
  final Map<String, AudioPlayer> _players = {};

  @override
  Future<void> playTick() => _play(tick);

  @override
  Future<void> playGo() => _play(go);

  @override
  Future<void> playCorrect() => _play(correct);

  @override
  Future<void> playWrong() => _play(wrong);

  Future<void> _play(String file) async {
    try {
      AudioPlayer player = _players.putIfAbsent(file, AudioPlayer.new);
      await player.stop();
      await player.play(
        AssetSource(file),
        // Music from other apps keeps playing.
        ctx: AudioContextConfig(focus: AudioContextConfigFocus.mixWithOthers)
            .build(),
        mode: PlayerMode.lowLatency,
      );
    } catch (e) {
      debugPrint('Could not play $file: $e');
    }
  }

  @override
  Future<void> dispose() async {
    for (AudioPlayer player in _players.values) {
      await player.dispose();
    }
    _players.clear();
  }
}
