import 'package:flutter/material.dart';

import '../../data/models/practice_language.dart';

/// Chips to pick one or more practice languages. At least one language stays
/// selected: deselecting the last one is ignored.
class LanguageSelector extends StatelessWidget {
  const LanguageSelector({
    super.key,
    required this.selected,
    required this.onChanged,
  });

  final Set<PracticeLanguage> selected;
  final ValueChanged<Set<PracticeLanguage>> onChanged;

  @override
  Widget build(BuildContext context) {
    return Wrap(
      spacing: 8,
      children: [
        for (final language in PracticeLanguage.values)
          FilterChip(
            label: Text(language.label),
            selected: selected.contains(language),
            onSelected: (isSelected) {
              final next = {...selected};
              isSelected ? next.add(language) : next.remove(language);
              if (next.isNotEmpty) onChanged(next);
            },
          ),
      ],
    );
  }
}
