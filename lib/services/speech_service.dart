import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:speech_to_text/speech_recognition_result.dart';
import 'package:speech_to_text/speech_to_text.dart' as stt;

/// Listens to the player's voice and gives back what was said.
abstract class SpeechService {
  /// Gets the speech recogniser ready. The first call asks for the
  /// microphone. False means there is no microphone permission or no
  /// recogniser on this phone.
  Future<bool> initialize();

  /// Listens for one phrase. Gives the final words, or null when nothing
  /// was said, there was an error, or [timeout] passed.
  Future<String?> listenOnce({Duration timeout = const Duration(seconds: 12)});

  /// Stops listening. A listenOnce that is waiting gives what it has heard.
  Future<void> stop();
}

/// The speech_to_text package (Lec8), with the guards from its loop:
/// initialised once, one listen at a time, the final result only, and a
/// time-out so the app never waits for ever.
class SpeechToTextService implements SpeechService {
  static const String localeId = 'en_US';

  /// How long to wait for the first words. A short answer ("option B") only
  /// arrives a moment after it was said, so this has to be generous.
  static const Duration firstWordsWait = Duration(seconds: 7);

  /// How long a silence ends the answer once some words were heard.
  static const Duration pauseAfterWords = Duration(seconds: 2);

  final stt.SpeechToText _speech;
  Future<bool>? _initializing;
  Completer<String?>? _pending;
  String _lastWords = '';

  /// Tests pass a fake recogniser.
  SpeechToTextService({stt.SpeechToText? speech})
    : _speech = speech ?? stt.SpeechToText();

  @override
  Future<bool> initialize() {
    return _initializing ??= _speech
        .initialize(onError: _onError, onStatus: _onStatus)
        .catchError((Object error) {
          debugPrint('Could not start speech recognition: $error');
          return false;
        });
  }

  void _onError(Object error) {
    debugPrint('Speech error: $error');
    _finish(null);
  }

  /// "done" means the microphone closed. The last partial words are used if
  /// there are any. If not, the result (or an error) can still be on its
  /// way, so listenOnce goes on waiting for it.
  void _onStatus(String status) {
    bool closed = status == 'done' || status == 'notListening';
    if (closed && _lastWords.isNotEmpty) {
      _finish(_lastWords);
    }
  }

  void _finish(String? words) {
    Completer<String?>? pending = _pending;
    if (pending != null && !pending.isCompleted) {
      pending.complete(words);
    }
  }

  void _onResult(SpeechRecognitionResult result) {
    _lastWords = result.recognizedWords;
    if (result.finalResult) {
      _finish(result.recognizedWords.isEmpty ? null : result.recognizedWords);
    } else if (_lastWords.isNotEmpty && _speech.isListening) {
      _speech.changePauseFor(pauseAfterWords);
    }
  }

  @override
  Future<String?> listenOnce({
    Duration timeout = const Duration(seconds: 12),
  }) async {
    if (!await initialize()) {
      return null;
    }
    // One turn at a time: a second call while listening gives up.
    if (_pending != null && !_pending!.isCompleted) {
      return null;
    }
    Completer<String?> done = Completer<String?>();
    _pending = done;
    _lastWords = '';
    try {
      await _speech.listen(
        onResult: _onResult,
        listenOptions: stt.SpeechListenOptions(
          pauseFor: firstWordsWait,
          localeId: localeId,
          partialResults: true,
        ),
      );
      return await done.future.timeout(
        timeout,
        onTimeout: () => _lastWords.isEmpty ? null : _lastWords,
      );
    } catch (error) {
      debugPrint('Could not listen: $error');
      return null;
    } finally {
      _pending = null;
      await _speech.stop();
    }
  }

  @override
  Future<void> stop() async {
    _finish(_lastWords.isEmpty ? null : _lastWords);
    await _speech.stop();
  }
}
