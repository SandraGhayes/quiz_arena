import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:quiz_arena/services/sound_service.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  for (final file in [
    AssetSoundService.tick,
    AssetSoundService.go,
    AssetSoundService.correct,
    AssetSoundService.wrong,
  ]) {
    test('$file is bundled with the app', () async {
      final data = await rootBundle.load('assets/$file');
      expect(data.lengthInBytes, greaterThan(44)); // more than a WAV header
    });
  }
}
