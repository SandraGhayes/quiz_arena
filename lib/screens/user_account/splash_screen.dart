import 'package:flutter/material.dart';

class SplashScreen extends StatelessWidget {
  const SplashScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;

    return Scaffold(
      backgroundColor: colors.surface,
      body: SafeArea(
        child: Center(
          child: Column(
            children: [
              const Spacer(flex: 3),
              Image.asset('assets/images/quiz_arena_logo.png', width: 28),
              const SizedBox(height: 12),
              Text(
                'Quiz Arena',
                style: theme.textTheme.titleLarge?.copyWith(
                  color: colors.primary,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                'Think. Play. Win.',
                style: theme.textTheme.bodySmall?.copyWith(
                  color: colors.primary,
                ),
              ),
              const Spacer(flex: 3),
              SizedBox(
                width: 20,
                height: 20,
                child: CircularProgressIndicator(
                  color: colors.primary,
                  backgroundColor: colors.primaryContainer,
                  strokeWidth: 2.5,
                  strokeCap: StrokeCap.round,
                  semanticsLabel: 'Starting Quiz Arena',
                ),
              ),
              const SizedBox(height: 10),
              Text(
                'Loading...',
                style: theme.textTheme.bodySmall?.copyWith(
                  color: colors.onSurfaceVariant,
                ),
              ),
              const Spacer(),
            ],
          ),
        ),
      ),
    );
  }
}
