import 'package:flutter_test/flutter_test.dart';
import 'package:quiz_arena/services/voice_answer_parser.dart';

void main() {
  const cities = ['Paris', 'London', 'Berlin', 'Madrid'];

  int? parse(String heard, [List<String> options = cities]) =>
      VoiceAnswerParser.parse(heard, options);

  group('letters', () {
    final cases = {
      'A': 0,
      'a': 0,
      'B': 1,
      'c': 2,
      'D': 3,
      'option B': 1,
      'Option c': 2,
      'answer d': 3,
      'the answer is a': 0,
      'letter b': 1,
      'choice c': 2,
      'I think it\'s B': 1,
      'B please': 1,
      'Option B, please.': 1,
      'final answer D': 3,
      'I choose C': 2,
    };
    cases.forEach((heard, index) {
      test('"$heard" is position $index', () {
        expect(parse(heard), index);
      });
    });
  });

  group('how a recogniser writes spoken letters', () {
    final cases = {'bee': 1, 'be': 1, 'see': 2, 'sea': 2, 'dee': 3, 'ay': 0};
    cases.forEach((heard, index) {
      test('"$heard" is position $index', () {
        expect(parse(heard), index);
      });
    });

    test('"option see" is the third answer', () {
      expect(parse('option see'), 2);
    });
  });

  group('numbers and ordinals', () {
    final cases = {
      'first': 0,
      'second': 1,
      'third': 2,
      'fourth': 3,
      'one': 0,
      'two': 1,
      'three': 2,
      'four': 3,
      '1': 0,
      '2': 1,
      '3': 2,
      '4': 3,
      'number three': 2,
      'option 4': 3,
      'the second one': 1,
    };
    cases.forEach((heard, index) {
      test('"$heard" is position $index', () {
        expect(parse(heard), index);
      });
    });
  });

  group('the text of the answer', () {
    test('the exact answer', () {
      expect(parse('Berlin'), 2);
    });

    test('ignores case and punctuation', () {
      expect(parse('MADRID!'), 3);
    });

    test('with chatty words around it', () {
      expect(parse('I think it is London'), 1);
      expect(parse("it's Paris please"), 0);
    });

    test('a spelling the recogniser got nearly right', () {
      expect(parse('Berlinn'), 2);
      expect(parse('Londen'), 1);
    });

    test('a long answer, said in full', () {
      const options = [
        'The Eiffel Tower',
        'Big Ben',
        'The Colosseum',
        'Statue of Liberty',
      ];
      expect(parse('the eiffel tower', options), 0);
      expect(parse('statue of liberty', options), 3);
    });

    test('a long answer, said without "the"', () {
      expect(parse('Colosseum', ['The Eiffel Tower', 'The Colosseum']), 1);
    });

    test('part of a long answer when only one answer has it', () {
      const options = ['The Eiffel Tower', 'Big Ben', 'The Colosseum'];
      expect(parse('eiffel', options), 0);
    });

    test('part of a long answer shared by two is not guessed', () {
      const options = ['New York', 'New Delhi', 'Paris', 'Rome'];
      expect(parse('new', options), isNull);
    });

    test('an ampersand answer is said as "and"', () {
      expect(parse('rock and roll', ['Rock & Roll', 'Jazz']), 0);
    });

    test('an answer with an apostrophe', () {
      expect(parse('shakespeare', ["Shakespeare's Globe", 'Big Ben']), 0);
    });

    test('numbers said as words match digit answers', () {
      expect(parse('forty', ['20', '40', '60', '80']), isNull);
      expect(parse('twenty', ['10', '20', '30', '40']), 1);
    });

    test('a number answer wins over the same number as a position', () {
      // "four" is the answer text here, not the fourth answer.
      expect(parse('four', ['3', '4', '5', '6']), 1);
    });

    test('but "option four" is still the fourth answer', () {
      expect(parse('option four', ['3', '4', '5', '6']), 3);
    });

    test('true and false questions', () {
      const options = ['True', 'False'];
      expect(parse('true', options), 0);
      expect(parse('False', options), 1);
      expect(parse('it is false', options), 1);
      expect(parse('B', options), 1);
    });
  });

  group('not sure means null', () {
    test('nothing heard', () {
      expect(parse(''), isNull);
      expect(parse('   '), isNull);
    });

    test('words that match nothing', () {
      expect(parse('banana'), isNull);
      expect(parse('what was the question'), isNull);
    });

    test('a position that is not on the screen', () {
      expect(parse('option D', ['True', 'False']), isNull);
      expect(parse('third', ['True', 'False']), isNull);
    });

    test('no answers at all', () {
      expect(parse('A', const []), isNull);
    });

    test('two answers that sound the same are a tie', () {
      expect(parse('berlin', ['Berlin', 'Berlin Wall']), 0);
      expect(parse('wall', ['Berlin Wall', 'Great Wall']), isNull);
    });

    test('a short word one letter off is not accepted', () {
      expect(parse('cat', ['car', 'bus', 'van', 'bike']), isNull);
    });

    test('a letter alone with a long sentence is not an answer', () {
      expect(parse('a very long sentence about nothing'), isNull);
    });

    test('a number word at the end of a sentence is not a position', () {
      expect(parse('that is a tough question number two'), isNull);
    });
  });

  group('hidden 50/50 answers', () {
    // The screen shows only two answers, so "B" is the second visible one.
    const visible = ['Paris', 'Madrid'];

    test('B is the second visible answer', () {
      expect(parse('B', visible), 1);
    });

    test('C and D are not available', () {
      expect(parse('C', visible), isNull);
      expect(parse('option d', visible), isNull);
    });

    test('a hidden answer is never returned, even when named', () {
      expect(parse('London', visible), isNull);
    });
  });
}
