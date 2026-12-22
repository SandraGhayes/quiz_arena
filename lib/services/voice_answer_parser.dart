/// Turns what the speech recogniser heard into the position of one of the
/// answers on screen. Pure Dart, so every rule here has a plain unit test.
///
/// It accepts three ways of answering:
///  * a letter after "option": "option B", also when the recogniser writes
///    the letter as a word ("option see"). A letter alone is too short for
///    the recogniser to hear, so it is not accepted
///  * a number or an ordinal: "second", "number three", "4"
///  * the text of the answer: "Paris", "I think it's Paris"
///
/// When it is not sure, it returns null. A wrong guess must never be
/// submitted for the player, so "not sure" is always the safe result.
class VoiceAnswerParser {
  const VoiceAnswerParser._();

  /// A text match must be at least this good...
  static const double minScore = 0.75;

  /// ...and this much better than the next best answer.
  static const double minGap = 0.15;

  /// What a letter after "option" means, as a position in the list.
  static const Map<String, int> _letters = {
    'a': 0,
    'ay': 0,
    'eh': 0,
    'aye': 0,
    'b': 1,
    'bee': 1,
    'be': 1,
    'c': 2,
    'see': 2,
    'sea': 2,
    'si': 2,
    'd': 3,
    'dee': 3,
    'de': 3,
  };

  /// What a spoken number means, as a position in the list.
  static const Map<String, int> _numbers = {
    'first': 0,
    'one': 0,
    '1': 0,
    '1st': 0,
    'second': 1,
    'two': 1,
    'too': 1,
    'to': 1,
    '2': 1,
    '2nd': 1,
    'third': 2,
    'three': 2,
    '3': 2,
    '3rd': 2,
    'fourth': 3,
    'four': 3,
    'for': 3,
    '4': 3,
    '4th': 3,
  };

  /// Words that say "this is a position, not the text of an answer".
  static const Set<String> _markers = {'option', 'letter', 'choice', 'number'};

  /// Polite or chatty words around the real answer.
  static const Set<String> _fillers = {
    'i',
    'think',
    'choose',
    'pick',
    'say',
    'select',
    'my',
    'the',
    'answer',
    'is',
    'its',
    'it',
    'final',
    'go',
    'with',
    'lets',
    'let',
    'will',
    'please',
    'um',
    'uh',
    'thanks',
    'thank',
    'you',
    'would',
    'like',
    'ill',
    'take',
    'guess',
    'maybe',
    'probably',
  };

  static const Map<String, String> _numberWords = {
    'zero': '0',
    'one': '1',
    'two': '2',
    'three': '3',
    'four': '4',
    'five': '5',
    'six': '6',
    'seven': '7',
    'eight': '8',
    'nine': '9',
    'ten': '10',
    'eleven': '11',
    'twelve': '12',
    'thirteen': '13',
    'fourteen': '14',
    'fifteen': '15',
    'sixteen': '16',
    'seventeen': '17',
    'eighteen': '18',
    'nineteen': '19',
    'twenty': '20',
  };

  static const Set<String> _articles = {'the', 'a', 'an'};

  /// Returns the index in [options] of the answer the player meant, or null.
  ///
  /// [options] are the answers as they are on screen, in order (a hidden
  /// 50/50 answer is simply not in the list), so "option B" is always the
  /// one the player can see.
  static int? parse(String transcript, List<String> options) {
    if (options.isEmpty) {
      return null;
    }
    List<String> heard = _words(transcript);
    if (heard.isEmpty) {
      return null;
    }

    // "option B": the player said it is a position, so it is one, even if
    // some answer happens to read "B".
    List<String> rest = _stripFillers(heard);
    bool explicit = rest.any(_markers.contains);
    rest = rest.where((word) => !_markers.contains(word)).toList();
    int? position = _position(rest, options.length, _numbers);
    if (explicit) {
      return position ?? _position(rest, options.length, _letters);
    }

    int? byText = _matchText(heard, options);
    return byText ?? position;
  }

  /// Lower case words, without punctuation.
  static List<String> _words(String text) {
    String cleaned = text
        .toLowerCase()
        .replaceAll('&', ' and ')
        .replaceAll("'s", '')
        .replaceAll("'", '')
        .replaceAll(RegExp(r'[^a-z0-9 ]'), ' ');
    return cleaned.split(RegExp(r'\s+')).where((w) => w.isNotEmpty).toList();
  }

  /// Takes the chatty words off both ends: "I think it's B please" -> [b].
  static List<String> _stripFillers(List<String> words) {
    int start = 0;
    int end = words.length;
    while (start < end && _fillers.contains(words[start])) {
      start++;
    }
    while (end > start && _fillers.contains(words[end - 1])) {
      end--;
    }
    return words.sublist(start, end);
  }

  /// "b", "second", "4": the position it has in [positions], if it fits the
  /// list.
  static int? _position(
    List<String> word,
    int optionCount,
    Map<String, int> positions,
  ) {
    // "the second one": the "one" only repeats the position before it.
    if (word.length == 2 && word.last == 'one' && word.first != 'one') {
      word = [word.first];
    }
    if (word.length != 1) {
      return null;
    }
    int? index = positions[word.first];
    if (index == null || index >= optionCount) {
      return null;
    }
    return index;
  }

  /// Finds the answer whose text is closest to what was heard.
  static int? _matchText(List<String> heard, List<String> options) {
    List<String> spoken = _forComparison(heard);
    List<double> scores = [
      for (String option in options)
        _score(spoken, _forComparison(_words(option))),
    ];

    int best = 0;
    for (int i = 1; i < scores.length; i++) {
      if (scores[i] > scores[best]) {
        best = i;
      }
    }
    if (scores[best] < minScore) {
      return null;
    }
    for (int i = 0; i < scores.length; i++) {
      if (i != best && scores[best] - scores[i] < minGap) {
        return null;
      }
    }
    return best;
  }

  /// Numbers are compared as digits ("four" and "4" are the same answer)
  /// and the, a, an are ignored.
  static List<String> _forComparison(List<String> words) {
    return [
      for (String word in words)
        if (!_articles.contains(word)) _numberWords[word] ?? word,
    ];
  }

  /// 1.0 for the same words, lower for a partial or spelled-nearly match.
  static double _score(List<String> spoken, List<String> option) {
    if (spoken.isEmpty || option.isEmpty) {
      return 0;
    }
    if (_sameWords(spoken, option)) {
      return 1;
    }
    // The player said more than the answer: "it is the Eiffel Tower please".
    if (_containsRun(spoken, option)) {
      return 0.95;
    }
    // The player said only a part of a long answer: "Eiffel".
    if (_containsRun(option, spoken) && spoken.join().length >= 4) {
      return 0.8;
    }
    // One word, spelled nearly the same: the recogniser's small mistakes.
    if (spoken.length == 1 && option.length == 1) {
      return _similarity(spoken.first, option.first);
    }
    return _wordOverlap(spoken, option);
  }

  static bool _sameWords(List<String> a, List<String> b) {
    if (a.length != b.length) {
      return false;
    }
    for (int i = 0; i < a.length; i++) {
      if (a[i] != b[i]) {
        return false;
      }
    }
    return true;
  }

  /// True when [inner] appears in [outer] as a run of whole words.
  static bool _containsRun(List<String> outer, List<String> inner) {
    for (int start = 0; start + inner.length <= outer.length; start++) {
      bool match = true;
      for (int i = 0; i < inner.length; i++) {
        if (outer[start + i] != inner[i]) {
          match = false;
          break;
        }
      }
      if (match) {
        return true;
      }
    }
    return false;
  }

  /// Share of the answer's words that were heard, kept below a clear match.
  static double _wordOverlap(List<String> spoken, List<String> option) {
    Set<String> heard = spoken.toSet();
    int shared = option.toSet().where(heard.contains).length;
    return 0.9 * shared / option.toSet().length;
  }

  /// 1 minus the edit distance divided by the longer word. Short words need
  /// to be exact: one letter off in "cat" and "car" is a different answer.
  static double _similarity(String a, String b) {
    int longer = a.length > b.length ? a.length : b.length;
    if (longer < 5) {
      return 0;
    }
    return 1 - _editDistance(a, b) / longer;
  }

  static int _editDistance(String a, String b) {
    List<int> previous = List.generate(b.length + 1, (i) => i);
    for (int i = 1; i <= a.length; i++) {
      List<int> current = List.filled(b.length + 1, 0);
      current[0] = i;
      for (int j = 1; j <= b.length; j++) {
        int cost = a[i - 1] == b[j - 1] ? 0 : 1;
        int best = previous[j - 1] + cost;
        if (previous[j] + 1 < best) {
          best = previous[j] + 1;
        }
        if (current[j - 1] + 1 < best) {
          best = current[j - 1] + 1;
        }
        current[j] = best;
      }
      previous = current;
    }
    return previous[b.length];
  }
}
