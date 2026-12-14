import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../providers/auth_provider.dart';
import '../../providers/profile_provider.dart';
import '../../utils/validators.dart';
import '../pass_and_play/pass_and_play_setup_screen.dart';

class CompleteProfileScreen extends StatefulWidget {
  const CompleteProfileScreen({super.key});

  @override
  State<CompleteProfileScreen> createState() => _CompleteProfileScreenState();
}

class _CompleteProfileScreenState extends State<CompleteProfileScreen> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _nickname;

  @override
  void initState() {
    super.initState();
    final profile = context.read<ProfileProvider>();
    final saved = profile.profile;
    _nickname = TextEditingController(
      text: saved?.nicknameLower ?? profile.pendingNickname ?? saved?.nickname,
    );
  }

  @override
  void dispose() {
    _nickname.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final profile = context.watch<ProfileProvider>();
    final auth = context.watch<AuthViewModel>();
    final busy = profile.isLoading || profile.isSaving || auth.isLoading;
    final message = profile.errorMessage ?? auth.errorMessage;
    return Scaffold(
      appBar: AppBar(title: const Text('Complete Profile')),
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 420),
              child: Form(
                key: _formKey,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    if (message != null) ...[
                      Text(message, textAlign: TextAlign.center),
                      const SizedBox(height: 16),
                    ],
                    if (profile.needsProfile) ...[
                      TextFormField(
                        controller: _nickname,
                        validator: validateNickname,
                        decoration: const InputDecoration(
                          labelText: 'Nickname',
                          helperText: '3–15 characters',
                          border: OutlineInputBorder(),
                        ),
                      ),
                      const SizedBox(height: 16),
                      FilledButton(
                        onPressed: busy
                            ? null
                            : () {
                                if (_formKey.currentState!.validate()) {
                                  FocusScope.of(context).unfocus();
                                  profile.save(_nickname.text.trim());
                                }
                              },
                        child: const Text('Save Profile'),
                      ),
                    ] else ...[
                      FilledButton(
                        onPressed: busy ? null : profile.refresh,
                        child: const Text('Try again'),
                      ),
                      TextButton(
                        onPressed: () => Navigator.push<void>(
                          context,
                          MaterialPageRoute(
                            builder: (context) =>
                                const PassAndPlaySetupScreen(),
                          ),
                        ),
                        child: const Text('Play offline'),
                      ),
                    ],
                    if (busy) const Center(child: CircularProgressIndicator()),
                    TextButton(
                      onPressed: busy ? null : auth.logout,
                      child: const Text('Logout'),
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
