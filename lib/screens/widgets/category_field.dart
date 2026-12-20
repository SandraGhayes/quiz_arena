import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../providers/categories_provider.dart';
import '../../theme/app_spacing.dart';

/// Category dropdown for the pass-and-play and challenge setup screens.
///
/// Needs a CategoriesProvider above it. While the list loads it shows a
/// spinner, and if loading fails it shows the error with a Retry button.
/// The value is the Open Trivia category name, or null for "Any category".
class CategoryField extends StatelessWidget {
  final String? value;
  final bool enabled;
  final ValueChanged<String?> onChanged;

  const CategoryField({
    super.key,
    required this.value,
    required this.onChanged,
    this.enabled = true,
  });

  @override
  Widget build(BuildContext context) {
    CategoriesProvider categories = context.watch<CategoriesProvider>();
    ColorScheme colors = Theme.of(context).colorScheme;
    TextTheme textTheme = Theme.of(context).textTheme;

    if (categories.isLoading) {
      return Row(
        children: [
          const SizedBox(
            width: 18,
            height: 18,
            child: CircularProgressIndicator(strokeWidth: 2),
          ),
          SizedBox(width: context.spacing.md),
          const Expanded(child: Text('Loading categories...')),
        ],
      );
    }
    if (categories.error != null) {
      return Row(
        children: [
          Expanded(
            child: Text(
              categories.error!,
              style: textTheme.bodyMedium?.copyWith(color: colors.error),
            ),
          ),
          TextButton(onPressed: categories.load, child: const Text('Retry')),
        ],
      );
    }
    return DropdownButtonFormField<String?>(
      initialValue: value,
      isExpanded: true,
      decoration: const InputDecoration(
        labelText: 'Category',
        border: OutlineInputBorder(),
      ),
      items: [
        const DropdownMenuItem<String?>(
          value: null,
          child: Text('Any category'),
        ),
        for (var category in categories.categories)
          DropdownMenuItem<String?>(
            value: category.name,
            child: Text(category.name, overflow: TextOverflow.ellipsis),
          ),
      ],
      onChanged: enabled ? onChanged : null,
    );
  }
}
