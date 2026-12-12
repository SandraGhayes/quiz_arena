import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../providers/pass_and_play_game.dart';
import '../../services/question_source.dart';
import 'pass_and_play_game_screen.dart';

class PassAndPlaySetupScreen extends StatefulWidget {
  const PassAndPlaySetupScreen({super.key});

  @override
  State<PassAndPlaySetupScreen> createState() =>
      _PassAndPlaySetupScreenState();
}

class _PassAndPlaySetupScreenState extends State<PassAndPlaySetupScreen> {
  static const int maxPlayers = 4;
  static const int maxNameLength = 15;

  final GlobalKey<FormState> _formKey = GlobalKey<FormState>();
  final List<TextEditingController> _nameControllers = List.generate(
    maxPlayers,
    (index) => TextEditingController(text: 'Player ${index + 1}'),
  );

  int _playerCount = 2;
  int _questionCount = 10;

  @override
  void dispose() {
    for (TextEditingController controller in _nameControllers) {
      controller.dispose();
    }
    super.dispose();
  }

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

    QuestionSource questionSource = context.read<QuestionSource>();

    Navigator.of(context).pushReplacement(
      MaterialPageRoute(
        builder: (context) => ChangeNotifierProvider(
          create: (context) => PassAndPlayGame(
            playerNames: names,
            questionCount: _questionCount,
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
            constraints: const BoxConstraints(maxWidth: 600),
            child: Form(
              key: _formKey,
              child: ListView(
                padding: const EdgeInsets.all(16),
                children: [
                  Text('Number of players', style: textTheme.titleMedium),
                  const SizedBox(height: 8),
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
                  const SizedBox(height: 24),
                  Text('Player names', style: textTheme.titleMedium),
                  const SizedBox(height: 8),
                  for (int i = 0; i < _playerCount; i++)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 8),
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
                  const SizedBox(height: 16),
                  Text('Number of questions', style: textTheme.titleMedium),
                  const SizedBox(height: 8),
                  SegmentedButton<int>(
                    segments: const [
                      ButtonSegment(value: 5, label: Text('5')),
                      ButtonSegment(value: 10, label: Text('10')),
                      ButtonSegment(value: 15, label: Text('15')),
                    ],
                    selected: {_questionCount},
                    onSelectionChanged: (selection) {
                      setState(() {
                        _questionCount = selection.first;
                      });
                    },
                  ),
                  const SizedBox(height: 24),
                  Text(
                    'Everyone answers the same questions on their own turn. '
                    'If two players have the same score, the one with the '
                    'faster total time wins.',
                    style: textTheme.bodyMedium,
                  ),
                  const SizedBox(height: 24),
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
