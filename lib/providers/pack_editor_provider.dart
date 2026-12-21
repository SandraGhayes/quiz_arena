import 'package:flutter/foundation.dart';

import '../models/question_pack.dart';
import '../services/pack_repository.dart';

class PackEditorProvider extends ChangeNotifier {
  PackEditorProvider(
    this._repository, {
    QuestionPack? pack,
    this._authorUid,
    this._ownerUid,
  }) : _original = pack,
       title = pack?.title ?? '',
       description = pack?.description ?? '',
       questions = List.of(pack?.questions ?? const <PackQuestion>[]);

  final PackRepository _repository;
  final QuestionPack? _original;
  final String? _authorUid;
  final String? _ownerUid;

  String title;
  String description;
  List<PackQuestion> questions;
  List<String> errors = [];
  bool isSaving = false;
  bool hasChanges = false;
  bool _disposed = false;

  bool get isEditing => _original != null;

  void setTitle(String value) {
    title = value;
    _changed();
  }

  void setDescription(String value) {
    description = value;
    _changed();
  }

  void addQuestion(PackQuestion question) {
    questions = [...questions, question];
    _changed();
  }

  void replaceQuestion(int index, PackQuestion question) {
    questions = List.of(questions)..[index] = question;
    _changed();
  }

  void removeQuestion(int index) {
    questions = List.of(questions)..removeAt(index);
    _changed();
  }

  void reorderQuestion(int oldIndex, int newIndex) {
    if (newIndex == oldIndex) {
      return;
    }
    List<PackQuestion> reordered = List.of(questions);
    PackQuestion moved = reordered.removeAt(oldIndex);
    reordered.insert(newIndex, moved);
    questions = reordered;
    _changed();
  }

  Future<QuestionPack?> save() async {
    if (isSaving) {
      return null;
    }
    isSaving = true;
    errors = [];
    _notify();

    try {
      QuestionPack? original = _original;
      QuestionPack saved = original == null
          ? await _repository.createPack(
              title: title,
              description: description,
              questions: questions,
              authorUid: _authorUid,
              ownerUid: _ownerUid,
            )
          : await _repository.updatePack(
              original.copyWith(
                title: title,
                description: description,
                questions: questions,
              ),
            );
      hasChanges = false;
      isSaving = false;
      _notify();
      return saved;
    } on PackValidationException catch (e) {
      errors = e.errors;
    } on StateError catch (e) {
      errors = [e.message];
    } catch (e) {
      errors = ['Could not save the pack. Please try again.'];
    }
    isSaving = false;
    _notify();
    return null;
  }

  void _changed() {
    hasChanges = true;
    errors = [];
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
