import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../providers/profile_provider.dart';
import '../../utils/validators.dart';

class EditProfileScreen extends StatefulWidget {
  const EditProfileScreen({
    super.key,
    required this.nickname,
    required this.email,
  });

  final String nickname;
  final String email;

  @override
  State<EditProfileScreen> createState() => _EditProfileScreenState();
}

class _EditProfileScreenState extends State<EditProfileScreen> {
  final _formKey = GlobalKey<FormState>();
  late final _nicknameController = TextEditingController(text: widget.nickname);

  Future<void> _save() async {
    final profile = context.read<ProfileProvider>();
    if (profile.isUpdating || !_formKey.currentState!.validate()) return;

    FocusScope.of(context).unfocus();
    final saved = await profile.updateNickname(_nicknameController.text);
    if (!mounted || !saved || ModalRoute.of(context)?.isCurrent != true) return;
    Navigator.pop(context, true);
  }

  @override
  void dispose() {
    _nicknameController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final profile = context.watch<ProfileProvider>();
    final isUpdating = profile.isUpdating;
    final message = profile.updateErrorMessage;
    final theme = Theme.of(context);
    final screen = Scaffold(
      appBar: AppBar(title: const Text('Edit Profile')),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 420),
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(24),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const Center(
                    child: CircleAvatar(
                      radius: 36,
                      child: Icon(Icons.person, size: 40),
                    ),
                  ),
                  const SizedBox(height: 24),
                  TextFormField(
                    controller: _nicknameController,
                    enabled: !isUpdating,
                    validator: validateNickname,
                    decoration: const InputDecoration(
                      labelText: 'Nickname',
                      helperText: '3–15 characters',
                      prefixIcon: Icon(Icons.person_outline),
                      border: OutlineInputBorder(),
                    ),
                  ),
                  const SizedBox(height: 12),
                  TextFormField(
                    initialValue: widget.email,
                    readOnly: true,
                    decoration: const InputDecoration(
                      labelText: 'Email',
                      prefixIcon: Icon(Icons.email_outlined),
                      border: OutlineInputBorder(),
                    ),
                  ),
                  const SizedBox(height: 16),
                  if (message != null) ...[
                    Text(
                      message,
                      style: theme.textTheme.bodyMedium?.copyWith(
                        color: theme.colorScheme.error,
                      ),
                    ),
                    const SizedBox(height: 8),
                  ],
                  FilledButton(
                    onPressed: isUpdating ? null : _save,
                    child: isUpdating
                        ? const SizedBox(
                            width: 20,
                            height: 20,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              semanticsLabel: 'Saving nickname',
                            ),
                          )
                        : const Text('Save Changes'),
                  ),
                  TextButton(
                    onPressed: isUpdating ? null : () => Navigator.pop(context),
                    child: const Text('Cancel'),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
    return PopScope(
      canPop: !isUpdating,
      child: Form(key: _formKey, child: screen),
    );
  }
}
