import 'sound_service.dart';

/// Wraps another [SoundService] and plays nothing while [enabled] returns
/// false. It reads the setting every time, so the Settings switch works
/// without restarting a game.
class SwitchableSoundService implements SoundService {
  final SoundService _inner;
  final bool Function() _enabled;

  SwitchableSoundService(this._inner, {required this._enabled});

  Future<void> _ifEnabled(Future<void> Function() play) async {
    if (_enabled()) {
      await play();
    }
  }

  @override
  Future<void> playTick() => _ifEnabled(_inner.playTick);

  @override
  Future<void> playGo() => _ifEnabled(_inner.playGo);

  @override
  Future<void> playCorrect() => _ifEnabled(_inner.playCorrect);

  @override
  Future<void> playWrong() => _ifEnabled(_inner.playWrong);

  @override
  Future<void> dispose() => _inner.dispose();
}
