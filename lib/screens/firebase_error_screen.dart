import 'package:flutter/material.dart';

import 'pass_and_play/pass_and_play_setup_screen.dart';
import '../theme/app_spacing.dart';

class FirebaseErrorScreen extends StatelessWidget {
  const FirebaseErrorScreen({super.key, required this.onRetry});

  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Scaffold(
      appBar: AppBar(title: const Text('Quiz Arena')),
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: EdgeInsets.all(context.spacing.xl),
            child: ConstrainedBox(
              constraints: BoxConstraints(maxWidth: context.spacing.formWidth),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    Icons.cloud_off,
                    size: 48,
                    color: theme.colorScheme.error,
                  ),
                  SizedBox(height: context.spacing.lg),
                  Text(
                    'Online features are unavailable',
                    style: theme.textTheme.headlineSmall,
                    textAlign: TextAlign.center,
                  ),
                  SizedBox(height: context.spacing.sm),
                  const Text(
                    'Quiz Arena couldn’t start its online services. '
                    'Try again or play Pass & Play offline.',
                    textAlign: TextAlign.center,
                  ),
                  SizedBox(height: context.spacing.xl),
                  FilledButton(
                    onPressed: onRetry,
                    child: const Text('Try again'),
                  ),
                  TextButton(
                    onPressed: () {
                      Navigator.of(context).push(
                        MaterialPageRoute<void>(
                          builder: (context) => const PassAndPlaySetupScreen(),
                        ),
                      );
                    },
                    child: const Text('Play offline'),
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
