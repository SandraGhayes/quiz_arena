import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../providers/categories_provider.dart';
import '../../providers/challenges_provider.dart';
import '../../services/api_question_source.dart';
import '../../services/challenge_service.dart';
import 'challenge_details_screen.dart';

class NewChallengeScreen extends StatefulWidget {
  const NewChallengeScreen({super.key});

  @override
  State<NewChallengeScreen> createState() => _NewChallengeScreenState();
}

class _NewChallengeScreenState extends State<NewChallengeScreen> {
  static const List<String> difficulties = ['easy', 'medium', 'hard'];

  final TextEditingController _nicknameController = TextEditingController();

  String? _category;
  String? _difficulty;
  int _questionCount = 5;
  bool _sending = false;
  String? _error;

  @override
  void dispose() {
    _nicknameController.dispose();
    super.dispose();
  }

  Future<void> _send() async {
    String nickname = _nicknameController.text.trim();
    if (nickname.isEmpty) {
      setState(() => _error = "Enter your friend's nickname.");
      return;
    }

    setState(() {
      _sending = true;
      _error = null;
    });

    ChallengesProvider provider = context.read<ChallengesProvider>();
    String? challengeId;
    String? error;
    try {
      challengeId = await provider.sendChallenge(
        nickname: nickname,
        category: _category,
        difficulty: _difficulty,
        questionCount: _questionCount,
      );
    } on ChallengeException catch (e) {
      error = e.message;
    } catch (e) {
      error = 'Could not send the challenge. Check your connection.';
    }

    if (!mounted) {
      return;
    }
    if (challengeId != null) {
      Navigator.of(context).pushReplacement(
        MaterialPageRoute(
          builder: (context) =>
              ChallengeDetailsScreen(challengeId: challengeId!),
        ),
      );
      return;
    }
    setState(() {
      _sending = false;
      _error = error;
    });
  }

  /// The category list comes from Open Trivia. The stored category is the
  /// API category name, which ApiQuestionSource turns back into an id.
  Widget _buildCategoryField(CategoriesProvider categories) {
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
              style: TextStyle(color: Theme.of(context).colorScheme.error),
            ),
          ),
          TextButton(onPressed: categories.load, child: const Text('Retry')),
        ],
      );
    }
    return DropdownButtonFormField<String?>(
      initialValue: _category,
      isExpanded: true,
      decoration: const InputDecoration(
        labelText: 'Category',
        border: OutlineInputBorder(),
      ),
      items: [
        const DropdownMenuItem<String?>(
          value: null,
          child: Text('Any category'),
        ),
        ...categories.categories.map(
          (category) => DropdownMenuItem<String?>(
            value: category.name,
            child: Text(category.name, overflow: TextOverflow.ellipsis),
          ),
        ),
      ],
      onChanged: _sending
          ? null
          : (value) => setState(() => _category = value),
    );
  }

  @override
  Widget build(BuildContext context) {
    return ChangeNotifierProvider(
      create: (context) =>
          CategoriesProvider(context.read<ApiQuestionSource>())..load(),
      child: _buildScaffold(context),
    );
  }

  Widget _buildScaffold(BuildContext context) {
    TextTheme textTheme = Theme.of(context).textTheme;

    return Scaffold(
      appBar: AppBar(title: const Text('New challenge')),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 600),
            child: ListView(
              padding: const EdgeInsets.all(16),
              children: [
                TextField(
                  controller: _nicknameController,
                  enabled: !_sending,
                  textInputAction: TextInputAction.done,
                  decoration: const InputDecoration(
                    labelText: "Friend's nickname",
                    prefixIcon: Icon(Icons.person_search),
                    border: OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: 24),
                Consumer<CategoriesProvider>(
                  builder: (context, categories, child) =>
                      _buildCategoryField(categories),
                ),
                const SizedBox(height: 16),
                DropdownButtonFormField<String?>(
                  initialValue: _difficulty,
                  decoration: const InputDecoration(
                    labelText: 'Difficulty',
                    border: OutlineInputBorder(),
                  ),
                  items: [
                    const DropdownMenuItem<String?>(
                      value: null,
                      child: Text('Any difficulty'),
                    ),
                    ...difficulties.map((difficulty) =>
                        DropdownMenuItem<String?>(
                          value: difficulty,
                          child: Text(difficulty),
                        )),
                  ],
                  onChanged: _sending
                      ? null
                      : (value) => setState(() => _difficulty = value),
                ),
                const SizedBox(height: 24),
                Text('Number of questions', style: textTheme.titleMedium),
                const SizedBox(height: 8),
                SegmentedButton<int>(
                  segments: const [
                    ButtonSegment(value: 5, label: Text('5')),
                    ButtonSegment(value: 10, label: Text('10')),
                    ButtonSegment(value: 15, label: Text('15')),
                  ],
                  selected: {_questionCount},
                  onSelectionChanged: _sending
                      ? null
                      : (selection) =>
                          setState(() => _questionCount = selection.first),
                ),
                if (_error != null) ...[
                  const SizedBox(height: 16),
                  Text(
                    _error!,
                    style: TextStyle(color: Theme.of(context).colorScheme.error),
                  ),
                ],
                const SizedBox(height: 24),
                FilledButton.icon(
                  onPressed: _sending ? null : _send,
                  icon: _sending
                      ? const SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Icon(Icons.send),
                  label: const Text('Send challenge'),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
