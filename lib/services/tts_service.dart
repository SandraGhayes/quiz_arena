import 'package:flutter/foundation.dart';
import 'package:flutter_tts/flutter_tts.dart';

/// Reads text aloud with the phone's own voice.
abstract class TtsService {
  /// Reads [text] and finishes when the reading is finished or stopped.
  /// [rate] goes from 0 (slowest) to 1 (fastest). Returns false when there
  /// is no voice to read with, so the app can say so instead of staying
  /// silent without a reason.
  Future<bool> speak(String text, {double rate = 0.5});

  /// Stops reading at once. Safe to call when nothing is being read.
  Future<void> stop();
}

/// The flutter_tts package (Lec8).
class FlutterTtsService implements TtsService {
  static const String language = 'en-US';

  FlutterTts? _tts;
  bool? _hasVoice;

  /// Set up on first use, once: wait for the speech to end (so the next step
  /// really starts after it), and check that the voice exists.
  Future<FlutterTts?> _ready() async {
    FlutterTts? tts = _tts;
    if (tts != null) {
      return _hasVoice == true ? tts : null;
    }
    tts = FlutterTts();
    _tts = tts;
    try {
      await tts.awaitSpeakCompletion(true);
      // Lec8: never assume a voice exists on the phone.
      _hasVoice = await tts.isLanguageAvailable(language) == true;
      if (_hasVoice == true) {
        await tts.setLanguage(language);
        await tts.setPitch(1.0);
        await tts.setVolume(1.0);
      }
    } catch (error) {
      debugPrint('Could not set up text to speech: $error');
      _hasVoice = false;
    }
    return _hasVoice == true ? tts : null;
  }

  @override
  Future<bool> speak(String text, {double rate = 0.5}) async {
    try {
      FlutterTts? tts = await _ready();
      if (tts == null) {
        return false;
      }
      await tts.setSpeechRate(rate.clamp(0.0, 1.0));
      await tts.speak(text);
      return true;
    } catch (error) {
      debugPrint('Could not read aloud: $error');
      return false;
    }
  }

  @override
  Future<void> stop() async {
    try {
      await _tts?.stop();
    } catch (error) {
      debugPrint('Could not stop reading: $error');
    }
  }
}
