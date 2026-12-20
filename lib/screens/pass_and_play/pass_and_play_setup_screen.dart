import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../providers/categories_provider.dart';
import '../../providers/pass_and_play_game.dart';
import '../../services/api_question_source.dart';
import '../../services/question_source.dart';
import '../../utils/validators.dart';
import '../widgets/category_field.dart';
import 'pass_and_play_game_screen.dart';
import '../../theme/app_spacing.dart';

/// Game setup for pass-and-play: 2-4 player names, category, difficulty
/// and 5-50 questions.
class PassAndPlaySetupScreen extends StatelessWidget {
  const PassAndPlaySetupScreen({super.key});

  @override
  Widget build(BuildContext context) {
    ApiQuestionSource? source = Provider.of<ApiQuestionSource?>(
      context,
      listen: false,
    );
    if (source == null) {
      return const _SetupForm(showCategories: false);
    }
    return ChangeNotifierProvider(
      create: (context) => CategoriesProvider(source)..load(),
      child: const _SetupForm(showCategories: true),
    );
  }
}

class _SetupForm extends StatefulWidget {
  final bool showCategories;

  const _SetupForm({required this.showCategories});

  @override
  State<_SetupForm> createState() => _SetupFormState();
}

class _SetupFormState extends State<_SetupForm> {
  static const int maxPlayers = 4;
  static const int maxNameLength = 15;
  static const String _any = 'any';
  static const List<String> _difficulties = [_any, 'easy', 'medium', 'hard'];

  final GlobalKey<FormState> _formKey = GlobalKey<FormState>();
  final List<TextEditingController> _nameControllers = List.generate(
    maxPlayers,
    (index) => TextEditingController(text: 'Player ${index + 1}'),
  );
  final TextEditingController _countController =
      TextEditingController(text: '10');

  int _playerCount = 2;
  String? _category;
  String _difficulty = _any;

  @override
  void dispose() {
    for (TextEditingController controller in _nameControllers) {
      controller.dispose();
    }
    _countController.dispose();
    super.dispose();
  }

  String _label(String difficulty) =>
      difficulty[0].toUpperCase() + difficulty.substring(1);

  /// Names are required and must be different, ignoring upper/lower case.
  String? _validateName(String? value, int index) {
    String name = (value ?? '').trim();
    if (name.isEmpty) {
      return 'Please enter a name';
    }
    for (int i = 0; i < index; i++) {
      String otherName = _nameControllers[i].text.trim();
      if (otherName.toLowerCase() == name.toLowerCase()) {
        return 'Each player needs a different name';
      }
    }
    return null;
  }

  void _startGame() {
    if (!_formKey.currentState!.validate()) {
      return;
    }

    List<String> names = _nameControllers
        .take(_playerCount)
        .map((controller) => controller.text.trim())
        .toList();
    int questionCount = int.parse(_countController.text.trim());
    String? difficulty = _difficulty == _any ? null : _difficulty;

    QuestionSource questionSource = context.read<QuestionSource>();

    Navigator.of(context).pushReplacement(
      MaterialPageRoute(
        builder: (context) => ChangeNotifierProvider(
          create: (context) => PassAndPlayGame(
            playerNames: names,
            questionCount: questionCount,
            category: _category,
            difficulty: difficulty,
            questionSource: questionSource,
          )..loadQuestions(),
          child: const PassAndPlayGameScreen(),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    TextTheme textTheme = Theme.of(context).textTheme;

    return Scaffold(
      appBar: AppBar(title: const Text('Pass & Play')),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: BoxConstraints(maxWidth: context.spacing.contentWidth),
            child: Form(
              key: _formKey,
              child: ListView(
                padding: EdgeInsets.all(context.spacing.lg),
                children: [
                  Text('Number of players', style: textTheme.titleMedium),
                  SizedBox(height: context.spacing.sm),
                  SegmentedButton<int>(
                    segments: const [
                      ButtonSegment(value: 2, label: Text('2')),
                      ButtonSegment(value: 3, label: Text('3')),
                      ButtonSegment(value: 4, label: Text('4')),
                    ],
                    selected: {_playerCount},
                    onSelectionChanged: (selection) {
                      setState(() {
                        _playerCount = selection.first;
                      });
                    },
                  ),
                  SizedBox(height: context.spacing.xl),
                  Text('Player names', style: textTheme.titleMedium),
                  SizedBox(height: context.spacing.sm),
                  for (int i = 0; i < _playerCount; i++)
                    Padding(
                      padding: EdgeInsets.only(bottom: context.spacing.sm),
                      child: TextFormField(
                        controller: _nameControllers[i],
                        maxLength: maxNameLength,
                        textCapitalization: TextCapitalization.words,
                        decoration: InputDecoration(
                          labelText: 'Player ${i + 1}',
                          prefixIcon: const Icon(Icons.person),
                          border: const OutlineInputBorder(),
                        ),
                        validator: (value) => _validateName(value, i),
                      ),
                    ),
                  if (widget.showCategories) ...[
                    SizedBox(height: context.spacing.lg),
                    Text('Category', style: textTheme.titleMedium),
                    SizedBox(height: context.spacing.sm),
                    CategoryField(
                      value: _category,
                      onChanged: (value) => setState(() => _category = value),
                    ),
                  ],
                  SizedBox(height: context.spacing.xl),
                  Text('Difficulty', style: textTheme.titleMedium),
                  SizedBox(height: context.spacing.sm),
                  SegmentedButton<String>(
                    segments: [
                      for (String difficulty in _difficulties)
                        ButtonSegment(
                          value: difficulty,
                          label: Text(_label(difficulty)),
                        ),
                    ],
                    selected: {_difficulty},
                    onSelectionChanged: (selection) {
                      setState(() {
                        _difficulty = selection.first;
                      });
                    },
                  ),
                  SizedBox(height: context.spacing.xl),
                  Text('Number of questions', style: textTheme.titleMedium),
                  SizedBox(height: context.spacing.sm),
                  TextFormField(
                    controller: _countController,
                    keyboardType: TextInputType.number,
                    textInputAction: TextInputAction.done,
                    decoration: const InputDecoration(
                      labelText: 'Questions (5-50)',
                      prefixIcon: Icon(Icons.format_list_numbered),
                      border: OutlineInputBorder(),
                    ),
                    validator: validateQuestionCount,
                  ),
                  SizedBox(height: context.spacing.xl),
                  Text(
                    'Everyone answers the same questions on their own turn. '
                    'If two players have the same score, the one with the '
                    'faster total time wins.',
                    style: textTheme.bodyMedium,
                  ),
                  SizedBox(height: context.spacing.xl),
                  FilledButton.icon(
                    onPressed: _startGame,
                    icon: const Icon(Icons.play_arrow),
                    label: const Text('Start game'),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
