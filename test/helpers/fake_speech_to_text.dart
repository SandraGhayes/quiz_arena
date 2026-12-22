import 'package:speech_to_text/speech_recognition_error.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:speech_to_text/speech_recognition_result.dart';
import 'package:speech_to_text/speech_to_text.dart';

/// Stands in for the speech_to_text package. The test decides when words,
/// a status or an error arrive.
class FakeSpeechToText extends Fake implements SpeechToText {
  SpeechErrorListener? _onError;
  SpeechStatusListener? _onStatus;
  SpeechResultListener? _onResult;

  SpeechListenOptions? options;
  Duration? changedPause;
  int stops = 0;

  @override
  bool isListening = false;

  @override
  Future<bool> initialize({
    SpeechErrorListener? onError,
    SpeechStatusListener? onStatus,
    dynamic debugLogging = false,
    Duration finalTimeout = SpeechToText.defaultFinalTimeout,
    List<SpeechConfigOption>? options,
  }) async {
    _onError = onError;
    _onStatus = onStatus;
    return true;
  }

  @override
  Future<dynamic> listen({
    SpeechResultListener? onResult,
    Duration? listenFor,
    Duration? pauseFor,
    String? localeId,
    SpeechSoundLevelChange? onSoundLevelChange,
    dynamic cancelOnError = false,
    dynamic partialResults = true,
    dynamic onDevice = false,
    ListenMode listenMode = ListenMode.confirmation,
    dynamic sampleRate = 0,
    SpeechListenOptions? listenOptions,
  }) async {
    _onResult = onResult;
    options = listenOptions;
    isListening = true;
  }

  @override
  void changePauseFor(Duration pauseFor) {
    changedPause = pauseFor;
  }

  @override
  Future<void> stop() async {
    stops++;
    isListening = false;
  }

  void hear(String words, {bool isFinal = false}) {
    _onResult!(
      SpeechRecognitionResult.init([
        SpeechRecognitionWords(words, null, 1),
      ], isFinal ? ResultType.finalResult : ResultType.partial),
    );
  }

  /// The microphone closes, as the package reports it.
  void close() {
    isListening = false;
    _onStatus!(SpeechToText.notListeningStatus);
    _onStatus!(SpeechToText.doneStatus);
  }

  void fail(String error) {
    _onError!(SpeechRecognitionError(error, true));
  }
}
