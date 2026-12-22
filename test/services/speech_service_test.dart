import 'package:flutter_test/flutter_test.dart';
import 'package:quiz_arena/services/speech_service.dart';

import '../helpers/fake_speech_to_text.dart';

void main() {
  late FakeSpeechToText recogniser;
  late SpeechToTextService service;

  setUp(() {
    recogniser = FakeSpeechToText();
    service = SpeechToTextService(speech: recogniser);
  });

  test(
    'a short answer that arrives after the microphone closed is kept',
    () async {
      final words = service.listenOnce();
      await pumpEventQueue();

      recogniser.close();
      await pumpEventQueue();
      recogniser.hear('option B', isFinal: true);

      expect(await words, 'option B');
    },
  );

  test(
    'waits long for the first words, then ends after a short pause',
    () async {
      final words = service.listenOnce();
      await pumpEventQueue();
      expect(recogniser.options!.pauseFor, SpeechToTextService.firstWordsWait);
      expect(recogniser.changedPause, isNull);

      recogniser.hear('eiffel');
      expect(recogniser.changedPause, SpeechToTextService.pauseAfterWords);

      recogniser.hear('eiffel tower', isFinal: true);
      expect(await words, 'eiffel tower');
    },
  );

  test('partial words are used when the microphone closes', () async {
    final words = service.listenOnce();
    await pumpEventQueue();

    recogniser.hear('paris');
    recogniser.close();

    expect(await words, 'paris');
  });

  test('an error with nothing heard gives null', () async {
    final words = service.listenOnce();
    await pumpEventQueue();

    recogniser.close();
    recogniser.fail('error_no_match');

    expect(await words, isNull);
    expect(recogniser.stops, 1);
  });

  test('the time-out gives the words heard so far, or null', () async {
    const short = Duration(milliseconds: 20);
    expect(await service.listenOnce(timeout: short), isNull);

    final words = service.listenOnce(timeout: short);
    await pumpEventQueue();
    recogniser.hear('london');
    expect(await words, 'london');
  });
}
