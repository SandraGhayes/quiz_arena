import '../models/question.dart';
import 'question_source.dart';

/// 20 built-in questions. Used before the API source existed, and handy
/// for quick manual testing.
class SampleQuestionSource implements QuestionSource {
  @override
  Future<List<Question>> getQuestions({
    required int amount,
    String? category,
    String? difficulty,
  }) async {
    await Future.delayed(const Duration(milliseconds: 300));

    List<Question> questions = _buildQuestions().where((question) {
      bool categoryMatches = category == null || question.category == category;
      bool difficultyMatches =
          difficulty == null || question.difficulty == difficulty;
      return categoryMatches && difficultyMatches;
    }).toList();

    questions.shuffle();
    return questions.take(amount).toList();
  }

  List<Question> _buildQuestions() {
    return [
      Question(
        text: 'What is the capital of Australia?',
        category: 'Geography',
        difficulty: 'easy',
        correctAnswer: 'Canberra',
        incorrectAnswers: ['Sydney', 'Melbourne', 'Perth'],
      ),
      Question(
        text: 'Which planet is known as the Red Planet?',
        category: 'Science',
        difficulty: 'easy',
        correctAnswer: 'Mars',
        incorrectAnswers: ['Venus', 'Jupiter', 'Mercury'],
      ),
      Question(
        text: 'How many continents are there on Earth?',
        category: 'Geography',
        difficulty: 'easy',
        correctAnswer: '7',
        incorrectAnswers: ['5', '6', '8'],
      ),
      Question(
        text: 'Who painted the Mona Lisa?',
        category: 'Art',
        difficulty: 'easy',
        correctAnswer: 'Leonardo da Vinci',
        incorrectAnswers: ['Michelangelo', 'Raphael', 'Vincent van Gogh'],
      ),
      Question(
        text: 'What is the chemical symbol for gold?',
        category: 'Science',
        difficulty: 'easy',
        correctAnswer: 'Au',
        incorrectAnswers: ['Ag', 'Go', 'Gd'],
      ),
      Question(
        text: 'Which language is used to write Flutter apps?',
        category: 'Computers',
        difficulty: 'easy',
        correctAnswer: 'Dart',
        incorrectAnswers: ['Kotlin', 'Swift', 'JavaScript'],
      ),
      Question(
        text: 'What is the largest ocean on Earth?',
        category: 'Geography',
        difficulty: 'easy',
        correctAnswer: 'Pacific Ocean',
        incorrectAnswers: ['Atlantic Ocean', 'Indian Ocean', 'Arctic Ocean'],
      ),
      Question(
        text: 'In which year did World War II end?',
        category: 'History',
        difficulty: 'medium',
        correctAnswer: '1945',
        incorrectAnswers: ['1939', '1944', '1950'],
      ),
      Question(
        text: 'What is the hardest natural substance?',
        category: 'Science',
        difficulty: 'medium',
        correctAnswer: 'Diamond',
        incorrectAnswers: ['Quartz', 'Iron', 'Granite'],
      ),
      Question(
        text: 'Which country gave the Statue of Liberty to the USA?',
        category: 'History',
        difficulty: 'medium',
        correctAnswer: 'France',
        incorrectAnswers: ['England', 'Spain', 'Italy'],
      ),
      Question(
        text: 'What does "HTTP" stand for?',
        category: 'Computers',
        difficulty: 'medium',
        correctAnswer: 'HyperText Transfer Protocol',
        incorrectAnswers: [
          'High Transfer Text Protocol',
          'HyperText Transmission Process',
          'Home Tool Transfer Protocol',
        ],
      ),
      Question(
        text: 'How many bones are in the adult human body?',
        category: 'Science',
        difficulty: 'medium',
        correctAnswer: '206',
        incorrectAnswers: ['186', '212', '250'],
      ),
      Question(
        text: 'Which river is the longest in Africa?',
        category: 'Geography',
        difficulty: 'medium',
        correctAnswer: 'Nile',
        incorrectAnswers: ['Congo', 'Niger', 'Zambezi'],
      ),
      Question(
        text: 'Who wrote "Romeo and Juliet"?',
        category: 'Literature',
        difficulty: 'medium',
        correctAnswer: 'William Shakespeare',
        incorrectAnswers: ['Charles Dickens', 'Jane Austen', 'Mark Twain'],
      ),
      Question(
        text: 'What is the smallest prime number?',
        category: 'Math',
        difficulty: 'medium',
        correctAnswer: '2',
        incorrectAnswers: ['0', '1', '3'],
      ),
      Question(
        text: 'Which ancient wonder was located in Alexandria?',
        category: 'History',
        difficulty: 'hard',
        correctAnswer: 'The Lighthouse',
        incorrectAnswers: [
          'The Hanging Gardens',
          'The Colossus',
          'The Temple of Artemis',
        ],
      ),
      Question(
        text: 'What is the speed of light in a vacuum (approx.)?',
        category: 'Science',
        difficulty: 'hard',
        correctAnswer: '300,000 km/s',
        incorrectAnswers: ['150,000 km/s', '30,000 km/s', '1,000,000 km/s'],
      ),
      Question(
        text: 'Which data structure works on a "first in, first out" basis?',
        category: 'Computers',
        difficulty: 'hard',
        correctAnswer: 'Queue',
        incorrectAnswers: ['Stack', 'Tree', 'Graph'],
      ),
      Question(
        text: 'What is the square root of 196?',
        category: 'Math',
        difficulty: 'hard',
        correctAnswer: '14',
        incorrectAnswers: ['12', '16', '18'],
      ),
      Question(
        text: 'Which element has the atomic number 1?',
        category: 'Science',
        difficulty: 'hard',
        correctAnswer: 'Hydrogen',
        incorrectAnswers: ['Helium', 'Oxygen', 'Carbon'],
      ),
    ];
  }
}
