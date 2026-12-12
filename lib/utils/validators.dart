import 'package:flutter/widgets.dart' show StringCharacters;

String? validateNickname(String? value) {
  final nickname = (value ?? '').trim();
  if (nickname.isEmpty) {
    return 'Please enter a nickname.';
  }
  final length = nickname.characters.length;
  if (length < 3 || length > 15) {
    return 'Nickname must be between 3 and 15 characters.';
  }
  if (!RegExp(r'^[A-Za-z0-9_]+$').hasMatch(nickname)) {
    return 'Use only letters, numbers and _.';
  }
  return null;
}

String? validateEmail(
  String? value, {
  String emptyMessage = 'Please enter an email address.',
}) {
  final email = (value ?? '').trim();
  if (email.isEmpty) {
    return emptyMessage;
  }
  if (!RegExp(r'^[^\s@]+@[^\s@]+\.[^\s@]+$').hasMatch(email)) {
    return 'Please enter a valid email address.';
  }
  return null;
}

String? validatePassword(String? value, {bool checkLength = true}) {
  final password = value ?? '';
  if (password.isEmpty) {
    return 'Please enter a password.';
  }
  if (checkLength && password.length < 6) {
    return 'Password must be at least 6 characters.';
  }
  return null;
}

String? validateConfirmPassword(String? value, String password) {
  if (value == null || value.isEmpty) {
    return 'Please confirm your password.';
  }
  if (value != password) {
    return 'Passwords do not match.';
  }
  return null;
}

/// Number of questions for a solo game: a whole number from 5 to 50
/// (50 is the most Open Trivia sends in one request).
String? validateQuestionCount(String? value) {
  final text = (value ?? '').trim();
  if (text.isEmpty) {
    return 'Please enter the number of questions.';
  }
  final count = int.tryParse(text);
  if (count == null) {
    return 'Please enter a whole number.';
  }
  if (count < 5 || count > 50) {
    return 'Choose between 5 and 50 questions.';
  }
  return null;
}
