import 'package:flutter/material.dart';

import '../../models/question_pack.dart';
import '../../utils/pack_validator.dart';
import '../../theme/app_spacing.dart';

class PackQuestionScreen extends StatefulWidget {
  const PackQuestionScreen({super.key, required this.number, this.question});

  static const List<String> optionLetters = ['A', 'B', 'C', 'D'];

  final int number;
  final PackQuestion? question;

  @override
  State<PackQuestionScreen> createState() => _PackQuestionScreenState();
}

class _PackQuestionScreenState extends State<PackQuestionScreen> {
  final GlobalKey<FormState> _formKey = GlobalKey<FormState>();
  late final TextEditingController _textController;
  late final List<TextEditingController> _optionControllers;
  int _correctIndex = 0;
  String? _error;

  @override
  void initState() {
    super.initState();
    PackQuestion? question = widget.question;
    _textController = TextEditingController(text: question?.text ?? '');
    List<String> options = question?.options ?? const ['', '', '', ''];
    _optionControllers = [
      for (String option in options) TextEditingController(text: option),
    ];
  }

  @override
  void dispose() {
    _textController.dispose();
    for (TextEditingController controller in _optionControllers) {
      controller.dispose();
    }
    super.dispose();
  }

  void _submit() {
    setState(() => _error = null);
    if (!_formKey.currentState!.validate()) {
      return;
    }
    List<String> options = _optionControllers
        .map((controller) => controller.text)
        .toList();
    PackQuestion question = PackQuestion(
      text: _textController.text,
      correctAnswer: options[_correctIndex],
      incorrectAnswers: [
        for (int i = 0; i < options.length; i++)
          if (i != _correctIndex) options[i],
      ],
    ).trimmed();

    String? error = PackValidator.validateQuestion(question);
    if (error != null) {
      setState(() => _error = error);
      return;
    }
    Navigator.of(context).pop(question);
  }

  @override
  Widget build(BuildContext context) {
    ThemeData theme = Theme.of(context);

    return Scaffold(
      appBar: AppBar(
        title: Text(widget.question == null ? 'New question' : 'Edit question'),
        actions: [TextButton(onPressed: _submit, child: const Text('Done'))],
      ),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: BoxConstraints(maxWidth: context.spacing.contentWidth),
            child: Form(
              key: _formKey,
              child: ListView(
                padding: EdgeInsets.all(context.spacing.lg),
                children: [
                  TextFormField(
                    controller: _textController,
                    decoration: InputDecoration(
                      labelText: 'Question ${widget.number}',
                      border: const OutlineInputBorder(),
                    ),
                    maxLength: PackValidator.maxQuestionLength,
                    minLines: 2,
                    maxLines: 4,
                    validator: PackValidator.validateQuestionText,
                  ),
                  SizedBox(height: context.spacing.sm),
                  Text(
                    'Options: tap the circle next to the correct one',
                    style: theme.textTheme.titleSmall,
                  ),
                  SizedBox(height: context.spacing.sm),
                  for (int i = 0; i < _optionControllers.length; i++)
                    _buildOption(i, theme),
                  if (_error != null)
                    Padding(
                      padding: EdgeInsets.only(top: context.spacing.sm),
                      child: Text(
                        _error!,
                        style: theme.textTheme.bodyMedium?.copyWith(
                          color: theme.colorScheme.error,
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildOption(int index, ThemeData theme) {
    String letter = PackQuestionScreen.optionLetters[index];
    bool isCorrect = index == _correctIndex;

    return Padding(
      padding: EdgeInsets.only(bottom: context.spacing.sm),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          IconButton(
            tooltip: 'Mark option $letter as correct',
            isSelected: isCorrect,
            icon: const Icon(Icons.radio_button_unchecked),
            selectedIcon: Icon(
              Icons.check_circle,
              color: theme.colorScheme.primary,
            ),
            onPressed: () => setState(() => _correctIndex = index),
          ),
          Expanded(
            child: TextFormField(
              controller: _optionControllers[index],
              decoration: InputDecoration(
                labelText: 'Option $letter',
                helperText: isCorrect ? 'Correct answer' : null,
                border: const OutlineInputBorder(),
              ),
              maxLength: PackValidator.maxOptionLength,
              validator: PackValidator.validateOption,
            ),
          ),
        ],
      ),
    );
  }
}
