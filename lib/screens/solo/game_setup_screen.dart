import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../providers/auth_provider.dart';
import '../../providers/categories_provider.dart';
import '../../providers/solo_game.dart';
import '../../services/api_question_source.dart';
import '../../services/offline_first_solo_result_saver.dart';
import '../../services/pending_score_store.dart';
import '../../services/question_source.dart';
import '../../services/score_sync.dart';
import '../../services/solo_result_saver.dart';
import '../../services/sound_service.dart';
import '../../utils/validators.dart';
import 'solo_game_screen.dart';

/// Picks category, difficulty and number of questions for a solo game.
class GameSetupScreen extends StatelessWidget {
  const GameSetupScreen({
    super.key,
    this.createResultSaver = FirestoreSoloResultSaver.new,
  });

  /// Tests pass a fake here, so they don't need Firebase.
  final SoloResultSaver Function() createResultSaver;

  @override
  Widget build(BuildContext context) {
    // The provider sits above the form, so the category list is not
    // loaded again when the screen rotates.
    return ChangeNotifierProvider(
      create: (context) =>
          CategoriesProvider(context.read<ApiQuestionSource>())..load(),
      child: _SetupForm(createResultSaver: createResultSaver),
    );
  }
}

class _SetupForm extends StatefulWidget {
  const _SetupForm({required this.createResultSaver});

  final SoloResultSaver Function() createResultSaver;

  @override
  State<_SetupForm> createState() => _SetupFormState();
}

class _SetupFormState extends State<_SetupForm> {
  static const String _any = 'any';
  static const List<String> _difficulties = [_any, 'easy', 'medium', 'hard'];

  final GlobalKey<FormState> _formKey = GlobalKey<FormState>();
  final TextEditingController _countController = TextEditingController(
    text: '10',
  );

  String? _category;
  String _difficulty = _any;

  @override
  void dispose() {
    _countController.dispose();
    super.dispose();
  }

  String _label(String difficulty) =>
      difficulty[0].toUpperCase() + difficulty.substring(1);

  void _startGame() {
    if (!_formKey.currentState!.validate()) {
      return;
    }
    int questionCount = int.parse(_countController.text.trim());
    String? difficulty = _difficulty == _any ? null : _difficulty;
    QuestionSource questionSource = context.read<QuestionSource>();

    AuthViewModel? auth = Provider.of<AuthViewModel?>(context, listen: false);
    var user = auth?.currentUser;
    final isGuest = user?.isAnonymous ?? false;
    final uid = user?.uid;

    final resultSaver = uid == null ? null : _createResultSaver(isGuest);

    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (context) => ChangeNotifierProvider(
          create: (context) => SoloGame(
            questionSource: questionSource,
            questionCount: questionCount,
            category: _category,
            difficulty: difficulty,
            uid: uid,
            resultSaver: resultSaver,
            sounds: Provider.of<SoundService?>(context, listen: false),
            savedMessage: isGuest
                ? 'Saved on this device. Create an account to sync your points.'
                : null,
          )..start(),
          child: const SoloGameScreen(),
        ),
      ),
    );
  }

  SoloResultSaver? _createResultSaver(bool isGuest) {
    PendingScoreStore? store = Provider.of<PendingScoreStore?>(
      context,
      listen: false,
    );
    if (store == null) {
      return isGuest ? null : widget.createResultSaver();
    }
    ScoreSync? scoreSync = Provider.of<ScoreSync?>(context, listen: false);
    return OfflineFirstSoloResultSaver(
      online: widget.createResultSaver(),
      store: store,
      afterUpload: scoreSync?.syncNow,
      localOnly: isGuest,
    );
  }

  @override
  Widget build(BuildContext context) {
    TextTheme textTheme = Theme.of(context).textTheme;

    return Scaffold(
      appBar: AppBar(title: const Text('Solo game')),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 600),
            child: Form(
              key: _formKey,
              child: ListView(
                padding: const EdgeInsets.all(16),
                children: [
                  Text('Category', style: textTheme.titleMedium),
                  const SizedBox(height: 8),
                  Consumer<CategoriesProvider>(
                    builder: (context, categories, child) =>
                        _buildCategoryField(context, categories),
                  ),
                  const SizedBox(height: 24),
                  Text('Difficulty', style: textTheme.titleMedium),
                  const SizedBox(height: 8),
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
                  const SizedBox(height: 24),
                  Text('Number of questions', style: textTheme.titleMedium),
                  const SizedBox(height: 8),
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
                  const SizedBox(height: 24),
                  Text(
                    'You have ${SoloGame.timeLimitSeconds} seconds per '
                    'question. Faster answers and streaks earn more points. '
                    'You can use 50/50 and Skip once each.',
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

  Widget _buildCategoryField(
    BuildContext context,
    CategoriesProvider categories,
  ) {
    ColorScheme colors = Theme.of(context).colorScheme;

    if (categories.isLoading) {
      return const Row(
        children: [
          SizedBox(
            width: 18,
            height: 18,
            child: CircularProgressIndicator(strokeWidth: 2),
          ),
          SizedBox(width: 12),
          Text('Loading categories...'),
        ],
      );
    }
    if (categories.error != null) {
      return Row(
        children: [
          Expanded(
            child: Text(
              categories.error!,
              style: TextStyle(color: colors.error),
            ),
          ),
          TextButton(onPressed: categories.load, child: const Text('Retry')),
        ],
      );
    }
    return DropdownButtonFormField<String?>(
      initialValue: _category,
      isExpanded: true,
      decoration: const InputDecoration(border: OutlineInputBorder()),
      items: [
        const DropdownMenuItem<String?>(
          value: null,
          child: Text('Any category'),
        ),
        for (var category in categories.categories)
          DropdownMenuItem<String?>(
            value: category.name,
            child: Text(category.name, overflow: TextOverflow.ellipsis),
          ),
      ],
      onChanged: (value) => setState(() => _category = value),
    );
  }
}
