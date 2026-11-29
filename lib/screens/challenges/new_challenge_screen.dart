import 'package:flutter/material.dart';

import '../../models/question.dart';
import '../../services/challenge_service.dart';
import '../../services/question_source.dart';
import '../../services/sample_question_source.dart';
import '../../services/user_service.dart';
import 'challenge_details_screen.dart';

class NewChallengeScreen extends StatefulWidget {
  final String uid;

  const NewChallengeScreen({super.key, required this.uid});

  @override
  State<NewChallengeScreen> createState() => _NewChallengeScreenState();
}

class _NewChallengeScreenState extends State<NewChallengeScreen> {
  static const List<String> categories = [
    'Art',
    'Computers',
    'Geography',
    'History',
    'Literature',
    'Math',
    'Science',
  ];
  static const List<String> difficulties = ['easy', 'medium', 'hard'];

  final TextEditingController _nicknameController = TextEditingController();
  final UserService _userService = UserService();
  final ChallengeService _challengeService = ChallengeService();
  final QuestionSource _questionSource = SampleQuestionSource();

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

    String? error;
    String? challengeId;
    try {
      UserProfile? me = await _userService.getUser(widget.uid);
      UserProfile? friend = await _userService.findByNickname(nickname);
      if (me == null) {
        error = 'Your profile was not found. Try logging in again.';
      } else if (friend == null) {
        error = 'No player is called "$nickname".';
      } else if (friend.uid == me.uid) {
        error = "You can't challenge yourself.";
      } else {
        List<Question> questions = await _questionSource.getQuestions(
          amount: _questionCount,
          category: _category,
          difficulty: _difficulty,
        );
        if (questions.isEmpty) {
          error = 'No questions match these settings. Try other ones.';
        } else {
          challengeId = await _challengeService.createChallenge(
            from: me,
            to: friend,
            category: _category,
            difficulty: _difficulty,
            questions: questions,
          );
        }
      }
    } catch (e) {
      error = 'Could not send the challenge. Check your connection.';
    }

    if (!mounted) {
      return;
    }
    if (challengeId != null) {
      Navigator.of(context).pushReplacement(
        MaterialPageRoute(
          builder: (context) => ChallengeDetailsScreen(
            challengeId: challengeId!,
            uid: widget.uid,
          ),
        ),
      );
      return;
    }
    setState(() {
      _sending = false;
      _error = error;
    });
  }

  @override
  Widget build(BuildContext context) {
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
                DropdownButtonFormField<String?>(
                  initialValue: _category,
                  decoration: const InputDecoration(
                    labelText: 'Category',
                    border: OutlineInputBorder(),
                  ),
                  items: [
                    const DropdownMenuItem<String?>(
                      value: null,
                      child: Text('Any category'),
                    ),
                    ...categories.map((category) => DropdownMenuItem<String?>(
                          value: category,
                          child: Text(category),
                        )),
                  ],
                  onChanged: _sending
                      ? null
                      : (value) => setState(() => _category = value),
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
