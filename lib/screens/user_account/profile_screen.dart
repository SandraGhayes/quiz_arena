import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../providers/auth_provider.dart';
import '../../providers/profile_provider.dart';
import 'edit_profile_screen.dart';
import 'sign_up.dart';

class ProfileScreen extends StatelessWidget {
  const ProfileScreen({super.key});

  Future<void> _editProfile(
    BuildContext context,
    String nickname,
    String email,
  ) async {
    final profile = context.read<ProfileProvider>();
    profile.clearUpdateError();
    final updated = await Navigator.push<bool>(
      context,
      MaterialPageRoute(
        builder: (context) =>
            EditProfileScreen(nickname: nickname, email: email),
      ),
    );
    if (!context.mounted || updated != true) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Profile updated successfully.')),
    );
  }

  Future<void> _openGuestUpgrade(BuildContext context) async {
    final created = await Navigator.push<bool>(
      context,
      MaterialPageRoute(
        builder: (context) => const SignUpScreen(isGuestUpgrade: true),
      ),
    );
    if (!context.mounted || created != true) return;

    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Account created successfully.')),
    );
  }

  Future<void> _confirmLogout(BuildContext context) async {
    final auth = context.read<AuthViewModel>();
    if (auth.isLoading) return;

    final isGuest = auth.isGuest;
    final action = await showDialog<String>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Log out?'),
        content: Text(
          isGuest
              ? 'You will lose access to your guest progress if you log out. Create an account to keep your progress.'
              : 'Do you want to log out of your account?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: const Text('Cancel'),
          ),
          if (isGuest) ...[
            TextButton(
              onPressed: () => Navigator.pop(dialogContext, 'logout'),
              child: const Text('Logout'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(dialogContext, 'create-account'),
              child: const Text('Create Account'),
            ),
          ] else
            FilledButton(
              onPressed: () => Navigator.pop(dialogContext, 'logout'),
              child: const Text('Logout'),
            ),
        ],
      ),
    );

    if (!context.mounted || auth.isLoading) return;

    if (action == 'create-account') {
      await _openGuestUpgrade(context);
      return;
    }
    if (action != 'logout') return;

    ScaffoldMessenger.of(context).hideCurrentSnackBar();
    final success = await auth.logout();
    if (!context.mounted || success) return;

    final message = auth.errorMessage;
    if (message != null) {
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(message)));
    }
  }

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthViewModel>();
    final profile = context.watch<ProfileProvider>();
    final message = profile.errorMessage;
    final isGuest = auth.isGuest;
    final isLoading = auth.isLoading;
    final email = auth.currentUser?.email ?? '';
    final savedName = profile.profile?.nickname;
    final nickname = savedName != null && savedName.isNotEmpty
        ? savedName
        : isGuest
        ? 'Guest'
        : 'Player';

    return Scaffold(
      appBar: AppBar(title: const Text('Profile')),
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
                  const SizedBox(height: 12),
                  Text(
                    nickname,
                    textAlign: TextAlign.center,
                    style: Theme.of(context).textTheme.headlineSmall,
                  ),
                  const SizedBox(height: 16),
                  ListTile(
                    title: const Text('Email'),
                    subtitle: Text(email.isEmpty ? 'Not registered' : email),
                  ),
                  ListTile(
                    title: const Text('Account type'),
                    subtitle: Text(isGuest ? 'Guest' : 'Registered'),
                  ),
                  const SizedBox(height: 16),
                  if (profile.isLoading)
                    const Center(child: CircularProgressIndicator()),
                  if (message != null) ...[
                    Text(message, textAlign: TextAlign.center),
                    TextButton(
                      onPressed: profile.refresh,
                      child: const Text('Try again'),
                    ),
                  ],
                  if (isGuest)
                    FilledButton(
                      onPressed: isLoading
                          ? null
                          : () => _openGuestUpgrade(context),
                      child: const Text('Create Account'),
                    )
                  else if (auth.currentUser != null &&
                      profile.profile?.isComplete == true)
                    FilledButton(
                      onPressed: isLoading
                          ? null
                          : () => _editProfile(context, nickname, email),
                      child: const Text('Edit Profile'),
                    ),
                  OutlinedButton(
                    onPressed: isLoading ? null : () => _confirmLogout(context),
                    child: isLoading
                        ? const SizedBox(
                            width: 20,
                            height: 20,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              semanticsLabel: 'Logging out',
                            ),
                          )
                        : const Text('Logout'),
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
