import '../models/question.dart';
import '../models/trivia_category.dart';
import 'api/api_exceptions.dart';
import 'question_source.dart';
import 'trivia_api.dart';

/// Gets questions from Open Trivia DB. This is the ApiQuestionSource the
/// README asks Member 2 to add; main.dart plugs it in as the QuestionSource.
class ApiQuestionSource implements QuestionSource {
  ApiQuestionSource(this._api);

  final TriviaApi _api;

  /// Open Trivia's limit for one request.
  static const maxAmount = 50;

  Future<List<TriviaCategory>>? _categories;

  /// All API categories, for the game setup screens. Loaded once and then
  /// kept in memory.
  Future<List<TriviaCategory>> getCategories() {
    final categories = _categories ??= _api.getCategories();
    // If loading failed, forget it so the next call tries again.
    categories.catchError((Object _) {
      _categories = null;
      return <TriviaCategory>[];
    });
    return categories;
  }

  /// [category] is a category name, the same text as Question.category.
  /// It is turned into the API's category id here.
  @override
  Future<List<Question>> getQuestions({
    required int amount,
    String? category,
    String? difficulty,
  }) async {
    return _api.getQuestions(
      amount: amount.clamp(1, maxAmount),
      categoryId: await _categoryId(category),
      difficulty: _difficulty(difficulty),
    );
  }

  Future<int?> _categoryId(String? name) async {
    if (name == null || name.trim().isEmpty || _isAny(name)) return null;
    final wanted = name.trim().toLowerCase();
    for (final category in await getCategories()) {
      if (category.name.toLowerCase() == wanted) return category.id;
    }
    throw InvalidRequestException('Unknown question category "$name".');
  }

  String? _difficulty(String? difficulty) {
    if (difficulty == null || difficulty.trim().isEmpty || _isAny(difficulty)) {
      return null;
    }
    return difficulty.trim().toLowerCase();
  }

  bool _isAny(String value) => value.trim().toLowerCase() == 'any';
}
