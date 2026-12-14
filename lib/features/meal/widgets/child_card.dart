import 'dart:math' as math;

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

  /// Card tap. Active only for a waiting child (starts the "before"
  /// handwashing) or a child at the table (opens the choice board,
  /// PRD F2, FR-2.10). A child who chose or finished opens nothing.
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
        onTap: progress.canStartBefore || progress.canOpenBoard ? onTap : null,
        child: Padding(
          padding: const EdgeInsets.all(10),
          child: LayoutBuilder(
            builder: (context, box) {
              // One scale per card size (all cards share a size, so all scale
              // alike): content grows on a tablet instead of floating small in
              // a large card. Base content is about 200x280 dp.
              final s = math
                  .min(box.maxHeight / 200, box.maxWidth / 280)
                  .clamp(1.0, 1.6);
              // Still scales down on short screens (a phone in landscape).
              return FittedBox(
                fit: BoxFit.scaleDown,
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    CircleAvatar(
                      radius: 24 * s,
                      backgroundColor: scheme.primaryContainer,
                      child: Text(
                        child.initial,
                        style: TextStyle(
                          fontSize: 22 * s,
                          color: scheme.onPrimaryContainer,
                        ),
                      ),
                    ),
                    SizedBox(height: 6 * s),
                    Text(
                      child.name,
                      style: TextStyle(
                        fontSize: 20 * s,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    SizedBox(height: 4 * s),
                    _StatusChip(
                      style: style,
                      label: progress.status.labelHe,
                      scale: s,
                    ),
                    if (progress.canStartAfter) ...[
                      SizedBox(height: 8 * s),
                      FilledButton.tonal(
                        onPressed: onFinishEating,
                        style: FilledButton.styleFrom(
                          minimumSize: Size(0, AppTheme.minStaffButton * s),
                          padding: EdgeInsets.symmetric(horizontal: 24 * s),
                          textStyle: TextStyle(
                            fontSize: 15 * s,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        child: const Text('סיום אכילה ← שטיפת ידיים'),
                      ),
                    ],
                  ],
                ),
              );
            },
          ),
        ),
      ),
    );
  }
}

class _StatusChip extends StatelessWidget {
  const _StatusChip({required this.style, required this.label, this.scale = 1});

  final StatusStyle style;
  final String label;
  final double scale;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: EdgeInsets.symmetric(
        horizontal: 10 * scale,
        vertical: 2 * scale,
      ),
      decoration: BoxDecoration(
        color: style.background,
        borderRadius: BorderRadius.circular(12 * scale),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(style.icon, size: 16 * scale, color: style.foreground),
          SizedBox(width: 4 * scale),
          Text(
            label,
            style: TextStyle(fontSize: 15 * scale, color: style.foreground),
          ),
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
