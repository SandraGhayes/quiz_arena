import 'package:flutter_test/flutter_test.dart';
import 'package:quiz_arena/services/switchable_sound_service.dart';

import '../helpers/fake_sound_service.dart';

void main() {
  group('SwitchableSoundService', () {
    test('plays every sound while sound effects are on', () async {
      final inner = FakeSoundService();
      final sounds = SwitchableSoundService(inner, enabled: () => true);

      await sounds.playTick();
      await sounds.playGo();
      await sounds.playCorrect();
      await sounds.playWrong();

      expect(inner.played, ['tick', 'go', 'correct', 'wrong']);
    });

    test('plays nothing while sound effects are off', () async {
      final inner = FakeSoundService();
      final sounds = SwitchableSoundService(inner, enabled: () => false);

      await sounds.playTick();
      await sounds.playCorrect();

      expect(inner.played, isEmpty);
    });

    test('follows the setting as it changes during the app run', () async {
      final inner = FakeSoundService();
      bool on = true;
      final sounds = SwitchableSoundService(inner, enabled: () => on);

      await sounds.playCorrect();
      on = false;
      await sounds.playWrong();
      on = true;
      await sounds.playGo();

      expect(inner.played, ['correct', 'go']);
    });
  });
}
