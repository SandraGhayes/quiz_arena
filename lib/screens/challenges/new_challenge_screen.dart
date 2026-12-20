import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../providers/categories_provider.dart';
import '../../providers/challenges_provider.dart';
import '../../services/api_question_source.dart';
import '../../services/challenge_service.dart';
import '../../utils/validators.dart';
import '../widgets/category_field.dart';
import 'challenge_details_screen.dart';
import '../../theme/app_spacing.dart';

/// Send a challenge: friend's nickname, category, difficulty and 5-50
/// questions. The questions are fetched once and stored in the challenge,
/// so both players answer exactly the same ones.
class NewChallengeScreen extends StatefulWidget {
  const NewChallengeScreen({super.key});

  @override
  State<NewChallengeScreen> createState() => _NewChallengeScreenState();
}

class _NewChallengeScreenState extends State<NewChallengeScreen> {
  static const List<String> difficulties = ['easy', 'medium', 'hard'];

  final GlobalKey<FormState> _formKey = GlobalKey<FormState>();
  final TextEditingController _nicknameController = TextEditingController();
  final TextEditingController _countController = TextEditingController(
    text: '5',
  );

  String? _category;
  String? _difficulty;
  bool _sending = false;
  String? _error;

  @override
  void dispose() {
    _nicknameController.dispose();
    _countController.dispose();
    super.dispose();
  }

  String? _validateFriend(String? value) {
    if ((value ?? '').trim().isEmpty) {
      return "Enter your friend's nickname.";
    }
    return validateNickname(value);
  }

  Future<void> _send() async {
    if (!_formKey.currentState!.validate()) {
      return;
    }
    String nickname = _nicknameController.text.trim();
    int questionCount = int.parse(_countController.text.trim());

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
        questionCount: questionCount,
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
    ColorScheme colors = Theme.of(context).colorScheme;

    return Scaffold(
      appBar: AppBar(title: const Text('New challenge')),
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
                    controller: _nicknameController,
                    enabled: !_sending,
                    textInputAction: TextInputAction.next,
                    decoration: const InputDecoration(
                      labelText: "Friend's nickname",
                      prefixIcon: Icon(Icons.person_search),
                      border: OutlineInputBorder(),
                    ),
                    validator: _validateFriend,
                  ),
                  SizedBox(height: context.spacing.xl),
                  CategoryField(
                    value: _category,
                    enabled: !_sending,
                    onChanged: (value) => setState(() => _category = value),
                  ),
                  SizedBox(height: context.spacing.lg),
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
                      for (String difficulty in difficulties)
                        DropdownMenuItem<String?>(
                          value: difficulty,
                          child: Text(difficulty),
                        ),
                    ],
                    onChanged: _sending
                        ? null
                        : (value) => setState(() => _difficulty = value),
                  ),
                  SizedBox(height: context.spacing.lg),
                  TextFormField(
                    controller: _countController,
                    enabled: !_sending,
                    keyboardType: TextInputType.number,
                    textInputAction: TextInputAction.done,
                    decoration: const InputDecoration(
                      labelText: 'Questions (5-50)',
                      prefixIcon: Icon(Icons.format_list_numbered),
                      border: OutlineInputBorder(),
                    ),
                    validator: validateQuestionCount,
                  ),
                  if (_error != null) ...[
                    SizedBox(height: context.spacing.lg),
                    Text(
                      _error!,
                      style: textTheme.bodyMedium?.copyWith(
                        color: colors.error,
                      ),
                    ),
                  ],
                  SizedBox(height: context.spacing.xl),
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
      ),
    );
  }
}
