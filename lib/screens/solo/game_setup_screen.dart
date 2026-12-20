import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../providers/auth_provider.dart';
import '../../models/daily_challenge.dart';
import '../../providers/categories_provider.dart';
import '../../providers/solo_game.dart';
import '../../services/api_question_source.dart';
import '../../services/offline_first_solo_result_saver.dart';
import '../../services/pending_score_store.dart';
import '../../services/question_source.dart';
import '../../services/score_sync.dart';
import '../../services/solo_result_saver.dart';
import '../../services/sound_service.dart';
import '../../theme/app_spacing.dart';
import '../../utils/validators.dart';
import 'solo_game_screen.dart';

/// Picks category, difficulty and number of questions for a solo game.
class GameSetupScreen extends StatelessWidget {
  const GameSetupScreen({
    super.key,
    this.createResultSaver = FirestoreSoloResultSaver.new,
    this.daily,
    this.onDailyFinished,
  });

  /// Set when the game is today's daily challenge. The category and the
  /// number of questions are then fixed, so only a Start button is shown.
  final DailyChallenge? daily;

  /// Called once when the daily challenge game is finished.
  final VoidCallback? onDailyFinished;

  /// Tests pass a fake here, so they don't need Firebase.
  final SoloResultSaver Function() createResultSaver;

  @override
  Widget build(BuildContext context) {
    // The provider sits above the form, so the category list is not
    // loaded again when the screen rotates.
    return ChangeNotifierProvider(
      create: (context) =>
          CategoriesProvider(context.read<ApiQuestionSource>())..load(),
      child: _SetupForm(
        createResultSaver: createResultSaver,
        daily: daily,
        onDailyFinished: onDailyFinished,
      ),
    );
  }
}

class _SetupForm extends StatefulWidget {
  const _SetupForm({
    required this.createResultSaver,
    this.daily,
    this.onDailyFinished,
  });

  final SoloResultSaver Function() createResultSaver;
  final DailyChallenge? daily;
  final VoidCallback? onDailyFinished;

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
    DailyChallenge? daily = widget.daily;
    // The daily challenge has no form to check.
    if (daily == null && !_formKey.currentState!.validate()) {
      return;
    }
    int questionCount = daily != null
        ? DailyChallenge.questionCount
        : int.parse(_countController.text.trim());
    String? category = daily != null ? daily.category : _category;
    String? difficulty = _difficulty == _any || daily != null
        ? null
        : _difficulty;
    QuestionSource questionSource = context.read<QuestionSource>();

    AuthViewModel? auth = Provider.of<AuthViewModel?>(context, listen: false);
    var user = auth?.currentUser;
    final isGuest = user?.isAnonymous ?? false;
    final uid = user?.uid;

    final resultSaver = uid == null ? null : _createResultSaver(isGuest);

    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (context) => ChangeNotifierProvider(
          create: (context) {
            SoloGame game = SoloGame(
              questionSource: questionSource,
              questionCount: questionCount,
              category: category,
              difficulty: difficulty,
              uid: uid,
              resultSaver: resultSaver,
              sounds: Provider.of<SoundService?>(context, listen: false),
              savedMessage: isGuest
                  ? 'Saved on this device. Create an account to sync your points.'
                  : null,
            );
            if (daily != null) {
              _reportDailyFinished(game);
            }
            return game..start();
          },
          child: const SoloGameScreen(),
        ),
      ),
    );
  }

  /// Tells the home screen once that the daily challenge game is finished.
  void _reportDailyFinished(SoloGame game) {
    bool reported = false;
    game.addListener(() {
      if (!reported && game.phase == SoloPhase.finished) {
        reported = true;
        widget.onDailyFinished?.call();
      }
    });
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
    DailyChallenge? daily = widget.daily;
    if (daily != null) {
      return _buildDaily(context, daily);
    }

    return Scaffold(
      appBar: AppBar(title: const Text('Solo game')),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: BoxConstraints(maxWidth: context.spacing.contentWidth),
            child: Form(
              key: _formKey,
              child: ListView(
                padding: EdgeInsets.all(context.spacing.lg),
                children: [
                  Text('Category', style: textTheme.titleMedium),
                  SizedBox(height: context.spacing.sm),
                  Consumer<CategoriesProvider>(
                    builder: (context, categories, child) =>
                        _buildCategoryField(context, categories),
                  ),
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
                    'You have ${SoloGame.timeLimitSeconds} seconds per '
                    'question. Faster answers and streaks earn more points. '
                    'You can use 50/50 and Skip once each.',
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

  /// Today's daily challenge: nothing to choose, just read and start.
  Widget _buildDaily(BuildContext context, DailyChallenge daily) {
    ThemeData theme = Theme.of(context);
    AppSpacing spacing = context.spacing;

    return Scaffold(
      appBar: AppBar(title: const Text('Daily challenge')),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: BoxConstraints(maxWidth: spacing.contentWidth),
            child: ListView(
              padding: spacing.page,
              shrinkWrap: true,
              children: [
                Icon(Icons.today, size: 64, color: theme.colorScheme.primary),
                SizedBox(height: spacing.lg),
                Text(
                  daily.categoryLabel,
                  textAlign: TextAlign.center,
                  style: theme.textTheme.headlineSmall,
                ),
                SizedBox(height: spacing.sm),
                Text(
                  '${DailyChallenge.questionCount} questions, any difficulty. '
                  'You have ${SoloGame.timeLimitSeconds} seconds per question. '
                  'Finish it to keep your streak going.',
                  textAlign: TextAlign.center,
                  style: theme.textTheme.bodyMedium,
                ),
                SizedBox(height: spacing.xl),
                FilledButton.icon(
                  key: const ValueKey('startDaily'),
                  onPressed: _startGame,
                  icon: const Icon(Icons.play_arrow),
                  label: const Text('Start daily challenge'),
                ),
              ],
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
      return Row(
        children: [
          const SizedBox(
            width: 18,
            height: 18,
            child: CircularProgressIndicator(strokeWidth: 2),
          ),
          SizedBox(width: context.spacing.md),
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
              style: Theme.of(context).textTheme.bodyMedium?.copyWith(color: colors.error),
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
