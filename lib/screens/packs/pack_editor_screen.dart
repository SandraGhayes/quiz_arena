import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../models/question_pack.dart';
import '../../providers/pack_editor_provider.dart';
import '../../services/pack_repository.dart';
import '../../utils/pack_validator.dart';
import 'pack_question_screen.dart';
import '../../theme/app_spacing.dart';

class PackEditorScreen extends StatelessWidget {
  const PackEditorScreen({super.key, this.pack, this.authorUid, this.ownerUid});

  final QuestionPack? pack;
  final String? authorUid;
  final String? ownerUid;

  @override
  Widget build(BuildContext context) {
    return ChangeNotifierProvider(
      create: (context) => PackEditorProvider(
        context.read<PackRepository>(),
        pack: pack,
        authorUid: authorUid,
        ownerUid: ownerUid,
      ),
      child: const _PackEditorView(),
    );
  }
}

class _PackEditorView extends StatefulWidget {
  const _PackEditorView();

  @override
  State<_PackEditorView> createState() => _PackEditorViewState();
}

class _PackEditorViewState extends State<_PackEditorView> {
  final GlobalKey<FormState> _formKey = GlobalKey<FormState>();
  late final TextEditingController _titleController;
  late final TextEditingController _descriptionController;

  @override
  void initState() {
    super.initState();
    PackEditorProvider editor = context.read<PackEditorProvider>();
    _titleController = TextEditingController(text: editor.title);
    _descriptionController = TextEditingController(text: editor.description);
  }

  @override
  void dispose() {
    _titleController.dispose();
    _descriptionController.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) {
      return;
    }
    PackEditorProvider editor = context.read<PackEditorProvider>();
    NavigatorState navigator = Navigator.of(context);
    QuestionPack? saved = await editor.save();
    if (saved != null) {
      navigator.pop(true);
    }
  }

  Future<void> _addQuestion() async {
    PackEditorProvider editor = context.read<PackEditorProvider>();
    PackQuestion? question = await Navigator.of(context).push<PackQuestion>(
      MaterialPageRoute(
        builder: (context) =>
            PackQuestionScreen(number: editor.questions.length + 1),
      ),
    );
    if (question != null) {
      editor.addQuestion(question);
    }
  }

  Future<void> _editQuestion(int index) async {
    PackEditorProvider editor = context.read<PackEditorProvider>();
    PackQuestion? question = await Navigator.of(context).push<PackQuestion>(
      MaterialPageRoute(
        builder: (context) => PackQuestionScreen(
          number: index + 1,
          question: editor.questions[index],
        ),
      ),
    );
    if (question != null) {
      editor.replaceQuestion(index, question);
    }
  }

  Future<bool> _confirmDiscard() async {
    bool? discard = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Discard changes?'),
        content: const Text('Your changes to this pack have not been saved.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('Keep editing'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text('Discard'),
          ),
        ],
      ),
    );
    return discard == true;
  }

  @override
  Widget build(BuildContext context) {
    PackEditorProvider editor = context.watch<PackEditorProvider>();
    TextTheme textTheme = Theme.of(context).textTheme;
    bool canAddMore = editor.questions.length < PackValidator.maxQuestions;

    return PopScope(
      canPop: !editor.hasChanges,
      onPopInvokedWithResult: (didPop, result) async {
        if (didPop) {
          return;
        }
        NavigatorState navigator = Navigator.of(context);
        if (await _confirmDiscard()) {
          navigator.pop(false);
        }
      },
      child: Scaffold(
        appBar: AppBar(
          title: Text(editor.isEditing ? 'Edit pack' : 'New pack'),
          actions: [
            TextButton(
              onPressed: editor.isSaving ? null : _save,
              child: const Text('Save'),
            ),
          ],
        ),
        body: SafeArea(
          child: Center(
            child: ConstrainedBox(
              constraints: BoxConstraints(
                maxWidth: context.spacing.contentWidth,
              ),
              child: Form(
                key: _formKey,
                child: ListView(
                  padding: EdgeInsets.all(context.spacing.lg),
                  children: [
                    if (editor.errors.isNotEmpty) ...[
                      _ErrorCard(errors: editor.errors),
                      SizedBox(height: context.spacing.lg),
                    ],
                    TextFormField(
                      controller: _titleController,
                      decoration: const InputDecoration(
                        labelText: 'Title',
                        border: OutlineInputBorder(),
                      ),
                      maxLength: PackValidator.maxTitleLength,
                      textInputAction: TextInputAction.next,
                      validator: PackValidator.validateTitle,
                      onChanged: editor.setTitle,
                    ),
                    SizedBox(height: context.spacing.sm),
                    TextFormField(
                      controller: _descriptionController,
                      decoration: const InputDecoration(
                        labelText: 'Description (optional)',
                        border: OutlineInputBorder(),
                      ),
                      maxLength: PackValidator.maxDescriptionLength,
                      minLines: 1,
                      maxLines: 3,
                      validator: PackValidator.validateDescription,
                      onChanged: editor.setDescription,
                    ),
                    SizedBox(height: context.spacing.lg),
                    Text(
                      'Questions (${editor.questions.length})',
                      style: textTheme.titleMedium,
                    ),
                    SizedBox(height: context.spacing.sm),
                    if (editor.questions.isEmpty)
                      Padding(
                        padding: EdgeInsets.symmetric(
                          vertical: context.spacing.sm,
                        ),
                        child: Text(
                          'No questions yet. Add at least one.',
                          style: textTheme.bodyMedium,
                        ),
                      ),
                    ReorderableListView.builder(
                      shrinkWrap: true,
                      physics: const NeverScrollableScrollPhysics(),
                      buildDefaultDragHandles: false,
                      itemCount: editor.questions.length,
                      onReorderItem: editor.reorderQuestion,
                      itemBuilder: (context, index) {
                        PackQuestion question = editor.questions[index];
                        return Card(
                          key: ObjectKey(question),
                          child: ListTile(
                            leading: ReorderableDragStartListener(
                              index: index,
                              child: const Icon(Icons.drag_handle),
                            ),
                            title: Text(
                              '${index + 1}. ${question.text}',
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                            ),
                            subtitle: Text('Answer: ${question.correctAnswer}'),
                            onTap: () => _editQuestion(index),
                            trailing: IconButton(
                              icon: const Icon(Icons.delete_outline),
                              tooltip: 'Remove question',
                              onPressed: () => editor.removeQuestion(index),
                            ),
                          ),
                        );
                      },
                    ),
                    SizedBox(height: context.spacing.sm),
                    OutlinedButton.icon(
                      onPressed: canAddMore ? _addQuestion : null,
                      icon: const Icon(Icons.add),
                      label: Text(
                        canAddMore
                            ? 'Add question'
                            : 'A pack can have at most '
                                  '${PackValidator.maxQuestions} questions',
                      ),
                    ),
                    SizedBox(height: context.spacing.xl),
                    FilledButton(
                      onPressed: editor.isSaving ? null : _save,
                      child: editor.isSaving
                          ? const SizedBox(
                              width: 20,
                              height: 20,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            )
                          : const Text('Save pack'),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _ErrorCard extends StatelessWidget {
  const _ErrorCard({required this.errors});

  final List<String> errors;

  @override
  Widget build(BuildContext context) {
    ColorScheme colors = Theme.of(context).colorScheme;
    return Card(
      color: colors.errorContainer,
      child: Padding(
        padding: EdgeInsets.all(context.spacing.md),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            for (String error in errors)
              Padding(
                padding: EdgeInsets.symmetric(vertical: context.spacing.xs),
                child: Text(
                  error,
                  style: Theme.of(context).textTheme.bodyMedium
                      ?.copyWith(color: colors.onErrorContainer),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
