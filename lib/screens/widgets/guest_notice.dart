import 'package:flutter/material.dart';

import '../user_account/sign_up.dart';

/// Shown to guests on screens that need a real account (challenges,
/// rankings, history). The button turns the guest into a normal account
/// and keeps the same user id.
class GuestNotice extends StatelessWidget {
  final IconData icon;
  final String message;

  const GuestNotice({super.key, required this.icon, required this.message});

  @override
  Widget build(BuildContext context) {
    TextTheme textTheme = Theme.of(context).textTheme;

    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 400),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(icon, size: 64),
              const SizedBox(height: 16),
              Text(
                message,
                textAlign: TextAlign.center,
                style: textTheme.bodyLarge,
              ),
              const SizedBox(height: 24),
              FilledButton.icon(
                onPressed: () {
                  Navigator.of(context).push(
                    MaterialPageRoute(
                      builder: (context) =>
                          const SignUpScreen(isGuestUpgrade: true),
                    ),
                  );
                },
                icon: const Icon(Icons.person_add),
                label: const Text('Create an account'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
