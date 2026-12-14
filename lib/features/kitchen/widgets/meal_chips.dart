import 'package:flutter/material.dart';

import '../../../core/app_theme.dart';
import '../../../core/utils/date_key.dart';
import '../../../models/meal_session.dart';

/// Today's meals at the top of the dashboard, open and closed; one may be
/// selected (PRD F3, FR-3.2, FR-3.10).
class MealChips extends StatelessWidget {
  const MealChips({
    super.key,
    required this.sessions,
    required this.selectedId,
    required this.onSelected,
  });

  final List<MealSession> sessions;
  final String? selectedId;
  final ValueChanged<String> onSelected;

  /// "צהריים · פתוחה" or "בוקר · נסגרה 09:40".
  static String labelOf(MealSession s) {
    final closedAt = s.closedAt;
    final state = s.isOpen
        ? 'פתוחה'
        : closedAt == null
        ? 'נסגרה'
        : 'נסגרה ${hourMinute(closedAt)}';
    return '${s.mealType.labelHe} · $state';
  }

  @override
  Widget build(BuildContext context) {
    return Wrap(
      spacing: 10,
      runSpacing: 8,
      children: [
        for (final s in sessions)
          ChoiceChip(
            label: Text(labelOf(s), style: const TextStyle(fontSize: 18)),
            selected: s.id == selectedId,
            showCheckmark: false,
            materialTapTargetSize: MaterialTapTargetSize.padded,
            labelPadding: const EdgeInsets.symmetric(horizontal: 12),
            visualDensity: VisualDensity.standard,
            side: BorderSide(
              color: Theme.of(context).colorScheme.outlineVariant,
            ),
            onSelected: (_) => onSelected(s.id),
            // Keep the chip at least as tall as a staff button.
            padding: EdgeInsets.symmetric(
              vertical: (AppTheme.minStaffButton - 36) / 2,
            ),
          ),
      ],
    );
  }
}
