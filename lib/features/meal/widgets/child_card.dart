import 'package:flutter/material.dart';

import '../../../core/app_theme.dart';
import '../../../models/child.dart';
import '../../../models/child_meal_progress.dart';

/// A fixed card for one child on the meal screen (PRD F1, FR-1.3, FR-1.4, FR-1.11).
class ChildCard extends StatelessWidget {
  const ChildCard({
    super.key,
    required this.child,
    required this.progress,
    this.onTap,
    this.onFinishEating,
  });

  final Child child;
  final ChildMealProgress progress;

  /// Starts the "before" handwashing. Only used for a waiting child.
  final VoidCallback? onTap;

  /// Staff button "finished eating → handwashing". Only for a child at the table.
  final VoidCallback? onFinishEating;

  @override
  Widget build(BuildContext context) {
    final style = StatusStyle.of(progress.status);
    final scheme = Theme.of(context).colorScheme;
    return Material(
      color: Colors.white,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(color: scheme.outlineVariant),
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: progress.canStartBefore ? onTap : null,
        child: Padding(
          padding: const EdgeInsets.all(10),
          // Scales down on short screens (e.g. a phone in landscape) instead of overflowing.
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                CircleAvatar(
                  radius: 24,
                  backgroundColor: scheme.primaryContainer,
                  child: Text(
                    child.initial,
                    style: TextStyle(
                      fontSize: 22,
                      color: scheme.onPrimaryContainer,
                    ),
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  child.name,
                  style: const TextStyle(
                    fontSize: 20,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 4),
                _StatusChip(style: style, label: progress.status.labelHe),
                if (progress.canStartAfter) ...[
                  const SizedBox(height: 8),
                  FilledButton.tonal(
                    onPressed: onFinishEating,
                    style: FilledButton.styleFrom(
                      minimumSize: const Size(0, AppTheme.minStaffButton),
                      textStyle: const TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    child: const Text('סיום אכילה ← שטיפת ידיים'),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _StatusChip extends StatelessWidget {
  const _StatusChip({required this.style, required this.label});

  final StatusStyle style;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 2),
      decoration: BoxDecoration(
        color: style.background,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(style.icon, size: 16, color: style.foreground),
          const SizedBox(width: 4),
          Text(label, style: TextStyle(fontSize: 15, color: style.foreground)),
        ],
      ),
    );
  }
}

/// Calm colour plus an icon per status, so meaning never depends on colour alone (FR-1.4).
class StatusStyle {
  const StatusStyle(this.icon, this.background, this.foreground);

  final IconData icon;
  final Color background;
  final Color foreground;

  static StatusStyle of(MealProgressStatus status) => switch (status) {
    MealProgressStatus.waiting => const StatusStyle(
      Icons.hourglass_empty,
      Color(0xFFEDEDED),
      Color(0xFF555555),
    ),
    MealProgressStatus.atMeal => const StatusStyle(
      Icons.restaurant,
      Color(0xFFDDE7F4),
      Color(0xFF2F4F7A),
    ),
    MealProgressStatus.chose => const StatusStyle(
      Icons.check_circle_outline,
      Color(0xFFF3E9D2),
      Color(0xFF6B5422),
    ),
    MealProgressStatus.done => const StatusStyle(
      Icons.done_all,
      Color(0xFFDDEEDD),
      Color(0xFF2F5E36),
    ),
  };
}
