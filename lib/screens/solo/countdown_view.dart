import 'package:flutter/material.dart';
import '../../theme/app_spacing.dart';

/// Full-screen 3, 2, 1, Go! before the first question. SoloGame owns the
/// timer, this widget only shows the current number.
class CountdownView extends StatelessWidget {
  /// 0 is shown as "Go!".
  final int secondsLeft;

  const CountdownView({super.key, required this.secondsLeft});

  @override
  Widget build(BuildContext context) {
    ColorScheme colors = Theme.of(context).colorScheme;
    String text = secondsLeft > 0 ? '$secondsLeft' : 'Go!';

    return SizedBox.expand(
      child: Padding(
        padding: EdgeInsets.all(context.spacing.xl),
        child: AnimatedSwitcher(
          duration: const Duration(milliseconds: 300),
          transitionBuilder: (child, animation) => ScaleTransition(
            scale: animation,
            child: FadeTransition(opacity: animation, child: child),
          ),
          child: FractionallySizedBox(
            // A new key for every number makes AnimatedSwitcher animate it.
            key: ValueKey(text),
            widthFactor: 0.6,
            heightFactor: 0.4,
            child: FittedBox(
              child: Text(
                text,
                style: Theme.of(context).textTheme.displayLarge?.copyWith(
                  color: colors.primary,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
