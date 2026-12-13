import '../models/question_pack.dart';

class PackValidator {
  static const int maxTitleLength = 50;
  static const int maxDescriptionLength = 200;
  static const int maxQuestionLength = 300;
  static const int maxOptionLength = 100;
  static const int wrongAnswerCount = 3;
  static const int minQuestions = 1;
  static const int maxQuestions = 50;

  static String? validateTitle(String? value) {
    String title = (value ?? '').trim();
    if (title.isEmpty) {
      return 'Please enter a title for the pack.';
    }
    if (title.length > maxTitleLength) {
      return 'The title can have at most $maxTitleLength characters.';
    }
    return null;
  }

  static String? validateDescription(String? value) {
    String description = (value ?? '').trim();
    if (description.length > maxDescriptionLength) {
      return 'The description can have at most $maxDescriptionLength characters.';
    }
    return null;
  }

  static String? validateQuestionText(String? value) {
    String text = (value ?? '').trim();
    if (text.isEmpty) {
      return 'Please enter the question.';
    }
    if (text.length > maxQuestionLength) {
      return 'The question can have at most $maxQuestionLength characters.';
    }
    return null;
  }

  static String? validateOption(String? value) {
    String option = (value ?? '').trim();
    if (option.isEmpty) {
      return 'Please fill in every option.';
    }
    if (option.length > maxOptionLength) {
      return 'An option can have at most $maxOptionLength characters.';
    }
    return null;
  }

  static String? validateQuestion(PackQuestion question) {
    String? textError = validateQuestionText(question.text);
    if (textError != null) {
      return textError;
    }
    if (question.incorrectAnswers.length != wrongAnswerCount) {
      return 'A question needs exactly one correct answer and '
          '$wrongAnswerCount wrong answers.';
    }
    for (String option in question.options) {
      String? optionError = validateOption(option);
      if (optionError != null) {
        return optionError;
      }
    }
    Set<String> distinct = question.options.map(_normalize).toSet();
    if (distinct.length != question.options.length) {
      return 'The four options must all be different.';
    }
    return null;
  }

  static List<String> validatePack(QuestionPack pack) {
    List<String> errors = [];

    String? titleError = validateTitle(pack.title);
    if (titleError != null) {
      errors.add(titleError);
    }
    String? descriptionError = validateDescription(pack.description);
    if (descriptionError != null) {
      errors.add(descriptionError);
    }

    if (pack.questions.length < minQuestions) {
      errors.add('Add at least $minQuestions question to the pack.');
    }
    if (pack.questions.length > maxQuestions) {
      errors.add('A pack can have at most $maxQuestions questions.');
    }

    Map<String, int> firstPosition = {};
    for (int i = 0; i < pack.questions.length; i++) {
      PackQuestion question = pack.questions[i];
      int number = i + 1;
      String? questionError = validateQuestion(question);
      if (questionError != null) {
        errors.add('Question $number: $questionError');
        continue;
      }
      String key = _normalize(question.text);
      int? earlier = firstPosition[key];
      if (earlier != null) {
        errors.add('Question $number is the same as question $earlier.');
      } else {
        firstPosition[key] = number;
      }
    }

    return errors;
  }

  static String _normalize(String value) {
    return value.trim().toLowerCase().replaceAll(RegExp(r'\s+'), ' ');
  }
}
