import 'package:flutter/material.dart';

import '../../theme/app_spacing.dart';

class SplashScreen extends StatelessWidget {
  const SplashScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final spacing = context.spacing;

    return Scaffold(
      backgroundColor: colors.surface,
      body: SafeArea(
        child: Center(
          child: Column(
            children: [
              const Spacer(flex: 3),
              // The logo and the name fade in and grow a little.
              TweenAnimationBuilder<double>(
                tween: Tween(begin: 0, end: 1),
                duration: const Duration(milliseconds: 700),
                curve: Curves.easeOutBack,
                builder: (context, value, child) => Opacity(
                  opacity: value.clamp(0.0, 1.0),
                  child: Transform.scale(
                    scale: 0.8 + 0.2 * value,
                    child: child,
                  ),
                ),
                child: Column(
                  children: [
                    Image.asset(
                      'assets/images/quiz_arena_logo.png',
                      width: spacing.xxl * 3,
                    ),
                    SizedBox(height: spacing.md),
                    Text(
                      'Quiz Arena',
                      style: theme.textTheme.headlineMedium?.copyWith(
                        color: colors.primary,
                      ),
                    ),
                    SizedBox(height: spacing.sm),
                    Text(
                      'Think. Play. Win.',
                      style: theme.textTheme.bodyMedium?.copyWith(
                        color: colors.primary,
                      ),
                    ),
                  ],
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
              SizedBox(height: context.spacing.md),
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
