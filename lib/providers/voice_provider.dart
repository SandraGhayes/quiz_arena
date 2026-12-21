import 'package:flutter/foundation.dart';

import '../models/app_settings.dart';
import '../models/question.dart';
import '../models/voice_command.dart';
import '../services/speech_service.dart';
import '../services/tts_service.dart';
import '../services/voice_answer_parser.dart';
import '../services/voice_command_parser.dart';

/// What the phone is doing with voice right now.
enum VoiceState { idle, speaking, listening }

/// Reading questions aloud and listening to answers and commands.
///
/// One thing at a time: the phone never listens while it talks (the
/// microphone would hear the app's own voice), and a new read or listen
/// replaces the one before it. Screens only call these methods and show
/// [state] and [message].
class VoiceProvider extends ChangeNotifier {
  final TtsService _tts;
  final SpeechService _speech;
  final AppSettings Function() _settings;

  VoiceState state = VoiceState.idle;

  /// Something to tell the player: what was heard, or what went wrong.
  String? message;

  /// A number that goes up with every new read or listen. An operation that
  /// finds it has changed knows it was replaced, and leaves the state alone.
  int _turn = 0;
  bool _disposed = false;

  VoiceProvider({
    required this._tts,
    required this._speech,
    required this._settings,
  });

  AppSettings get settings => _settings();

  /// The words read for one question: the question, then each answer with
  /// its letter, so "B" means something the player has heard.
  static String spokenText(Question question, List<String> answers) {
    StringBuffer text = StringBuffer(question.text);
    if (!question.text.trim().endsWith('?')) {
      text.write('.');
    }
    for (int i = 0; i < answers.length; i++) {
      text.write(' ${_letter(i)}: ${answers[i]}.');
    }
    return text.toString();
  }

  static String _letter(int index) => String.fromCharCode(65 + index);

  /// Reads a question and its answers. Without [force] it reads only when
  /// the "read questions aloud" setting is on, so the screens can call it
  /// for every new question; the speaker button uses [force].
  Future<void> readQuestion(
    Question question,
    List<String> answers, {
    bool force = false,
  }) async {
    if (!force && !settings.readAloud) {
      return;
    }
    int turn = ++_turn;
    await _tts.stop();
    _set(VoiceState.speaking, null);
    bool spoke = await _tts.speak(
      spokenText(question, answers),
      rate: settings.speechRate,
    );
    if (turn != _turn) {
      return;
    }
    _set(
      VoiceState.idle,
      spoke ? null : 'Reading aloud is not available on this phone.',
    );
  }

  /// Listens for the player's answer. Returns the position in [options] of
  /// the answer they chose, or null (and sets [message]) when nothing
  /// usable was heard.
  Future<int?> listenForAnswer(List<String> options) async {
    String? words = await _listen();
    if (words == null) {
      return null;
    }
    int? index = VoiceAnswerParser.parse(words, options);
    if (index == null) {
      message = 'I heard "$words", but that is not one of the answers.';
      notifyListeners();
    }
    return index;
  }

  /// Listens for a command such as "leaderboard" or "dark mode".
  Future<VoiceCommand?> listenForCommand() async {
    String? words = await _listen();
    if (words == null) {
      return null;
    }
    VoiceCommand? command = VoiceCommandParser.parse(words);
    if (command == null) {
      message = 'I heard "$words", but that is not a command I know.';
      notifyListeners();
    }
    return command;
  }

  /// One listening turn. Gives the words heard, or null with [message] set.
  Future<String?> _listen() async {
    if (state == VoiceState.listening) {
      return null;
    }
    int turn = ++_turn;
    // Stop reading first, so the microphone doesn't hear the phone.
    await _tts.stop();
    if (turn != _turn) {
      return null;
    }
    _set(VoiceState.listening, null);
    if (!await _speech.initialize()) {
      if (turn == _turn) {
        _set(
          VoiceState.idle,
          'Voice needs the microphone. Allow it in the phone settings.',
        );
      }
      return null;
    }
    String? words = await _speech.listenOnce();
    if (turn != _turn) {
      return null;
    }
    if (words == null || words.trim().isEmpty) {
      _set(VoiceState.idle, "I didn't hear anything. Try again.");
      return null;
    }
    _set(VoiceState.idle, null);
    return words;
  }

  /// Stops reading and listening. Used when a question is answered, when
  /// the screen closes and when the app goes to the background.
  Future<void> stop() async {
    _turn++;
    if (state != VoiceState.idle) {
      _set(VoiceState.idle, null);
    }
    await _tts.stop();
    await _speech.stop();
  }

  void clearMessage() {
    if (message != null) {
      message = null;
      _update();
    }
  }

  void _set(VoiceState newState, String? newMessage) {
    state = newState;
    message = newMessage;
    _update();
  }

  void _update() {
    if (!_disposed) {
      notifyListeners();
    }
  }

  @override
  void dispose() {
    _disposed = true;
    _turn++;
    _tts.stop();
    _speech.stop();
    super.dispose();
  }
}
