import 'package:quiz_arena/services/sound_service.dart';

/// Remembers which sounds were played, in order.
class FakeSoundService implements SoundService {
  final List<String> played = [];

  @override
  Future<void> playTick() async => played.add('tick');

  @override
  Future<void> playGo() async => played.add('go');

  @override
  Future<void> playCorrect() async => played.add('correct');

  @override
  Future<void> playWrong() async => played.add('wrong');

  @override
  Future<void> dispose() async {}
}
