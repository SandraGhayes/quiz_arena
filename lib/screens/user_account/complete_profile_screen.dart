import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../providers/auth_provider.dart';
import '../../providers/profile_provider.dart';
import '../../utils/validators.dart';
import '../pass_and_play/pass_and_play_setup_screen.dart';
import '../../theme/app_spacing.dart';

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

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;

    FocusScope.of(context).unfocus();
    await context.read<ProfileProvider>().save(_nickname.text.trim());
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
            padding: EdgeInsets.all(context.spacing.xl),
            child: ConstrainedBox(
              constraints: BoxConstraints(maxWidth: context.spacing.formWidth),
              child: Form(
                key: _formKey,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    if (message != null) ...[
                      Text(message, textAlign: TextAlign.center),
                      SizedBox(height: context.spacing.lg),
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
                      SizedBox(height: context.spacing.lg),
                      FilledButton(
                        onPressed: busy ? null : _submit,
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
