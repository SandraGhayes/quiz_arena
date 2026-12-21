import 'package:flutter/material.dart';

import '../../theme/app_spacing.dart';

/// The difficulty choice shared by the solo and pass-and-play setup screens.
///
/// Four chips that wrap onto a second line when the screen is narrow or the
/// text is large. (A SegmentedButton keeps its segments on one line and
/// overflowed on a 320 pixel phone.)
class DifficultySelector extends StatelessWidget {
  /// The value that means "any difficulty".
  static const String any = 'any';

  static const List<String> values = [any, 'easy', 'medium', 'hard'];

  final String value;
  final ValueChanged<String> onChanged;

  const DifficultySelector({
    super.key,
    required this.value,
    required this.onChanged,
  });

  static String label(String difficulty) =>
      difficulty[0].toUpperCase() + difficulty.substring(1);

  @override
  Widget build(BuildContext context) {
    return Wrap(
      spacing: context.spacing.sm,
      runSpacing: context.spacing.sm,
      children: [
        for (String difficulty in values)
          ChoiceChip(
            label: Text(label(difficulty)),
            selected: difficulty == value,
            onSelected: (selected) {
              if (selected) {
                onChanged(difficulty);
              }
            },
          ),
      ],
    );
  }
}
