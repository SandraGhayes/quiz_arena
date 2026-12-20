import 'dart:async';

import 'package:quiz_arena/services/speech_service.dart';
import 'package:quiz_arena/services/tts_service.dart';

/// Records what it was asked to read. With [holdSpeech] a reading goes on
/// until the test calls [finishSpeech] or the service is stopped.
class FakeTts implements TtsService {
  final List<String> spoken = [];
  final List<double> rates = [];
  int stops = 0;
  bool hasVoice = true;
  bool holdSpeech = false;
  Completer<void>? _speaking;

  bool get isSpeaking => _speaking != null && !_speaking!.isCompleted;

  @override
  Future<bool> speak(String text, {double rate = 0.5}) async {
    if (!hasVoice) {
      return false;
    }
    spoken.add(text);
    rates.add(rate);
    if (holdSpeech) {
      _speaking = Completer<void>();
      await _speaking!.future;
    }
    return true;
  }

  void finishSpeech() {
    if (isSpeaking) {
      _speaking!.complete();
    }
  }

  @override
  Future<void> stop() async {
    stops++;
    finishSpeech();
  }
}

/// Hears what the test tells it to. Set [heard] before the call, or hold the
/// listening with [holdListening] and finish it with [finishListening].
class FakeSpeech implements SpeechService {
  String? heard;
  bool ready = true;
  bool holdListening = false;
  int listens = 0;
  int initializes = 0;
  int stops = 0;
  Completer<String?>? _listening;

  @override
  Future<bool> initialize() async {
    initializes++;
    return ready;
  }

  @override
  Future<String?> listenOnce({
    Duration timeout = const Duration(seconds: 12),
  }) async {
    listens++;
    if (holdListening) {
      _listening = Completer<String?>();
      return _listening!.future;
    }
    return heard;
  }

  void finishListening([String? words]) {
    if (_listening != null && !_listening!.isCompleted) {
      _listening!.complete(words ?? heard);
    }
  }

  @override
  Future<void> stop() async {
    stops++;
    finishListening();
  }
}
