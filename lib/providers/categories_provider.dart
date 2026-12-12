import 'package:flutter/foundation.dart';

import '../models/trivia_category.dart';
import '../services/api/api_exceptions.dart';
import '../services/api_question_source.dart';

/// Loads the Open Trivia category list for setup screens.
/// Screen -> CategoriesProvider -> ApiQuestionSource.
class CategoriesProvider extends ChangeNotifier {
  CategoriesProvider(this._source);

  final ApiQuestionSource _source;

  List<TriviaCategory> categories = [];
  bool isLoading = false;
  String? error;
  bool _disposed = false;

  Future<void> load() async {
    isLoading = true;
    error = null;
    _notify();
    try {
      categories = await _source.getCategories();
    } on ApiException catch (e) {
      error = e.message;
    } catch (e) {
      error = 'Could not load the categories.';
    }
    isLoading = false;
    _notify();
  }

  void _notify() {
    if (!_disposed) notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}
