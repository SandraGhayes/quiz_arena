import 'package:flutter/material.dart';

import 'edit_profile_screen.dart';

class ProfileScreen extends StatelessWidget {
  const ProfileScreen({super.key});

  @override
  Widget build(BuildContext context) {
    const nickname = 'QuizMaster';
    const email = 'player@example.com';
    const accountType = 'Registered';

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
                  const ListTile(title: Text('Email'), subtitle: Text(email)),
                  const ListTile(
                    title: Text('Account type'),
                    subtitle: Text(accountType),
                  ),
                  const SizedBox(height: 16),
                  FilledButton(
                    onPressed: () {
                      Navigator.push<void>(
                        context,
                        MaterialPageRoute(
                          builder: (context) => const EditProfileScreen(
                            nickname: nickname,
                            email: email,
                          ),
                        ),
                      );
                    },
                    child: const Text('Edit Profile'),
                  ),
                  OutlinedButton(onPressed: () {}, child: const Text('Logout')),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
