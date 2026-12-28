import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../core/app_theme.dart';
import '../../../models/child.dart';
import '../../../models/child_meal_progress.dart';

/// A fixed card for one child on the meal screen (PRD F1, FR-1.3, FR-1.4,
/// FR-1.11; PRD F4, FR-4.1, FR-4.6, FR-4.13, FR-4.16).
class ChildCard extends StatelessWidget {
  const ChildCard({
    super.key,
    required this.child,
    required this.progress,
    this.onTap,
    this.onFinishEating,
    this.onAnotherPlate,
    this.onChoosePlate,
  });

  final Child child;
  final ChildMealProgress progress;

  /// Card tap. Active only for a waiting child (starts the "before"
  /// handwashing) or a child at the table (opens the choice board,
  /// PRD F2, FR-2.10). A child who chose or finished opens nothing.
  final VoidCallback? onTap;

  /// Staff button "finished eating → handwashing". Only for a child at the table.
  final VoidCallback? onFinishEating;

  /// "Another plate", for a child with a saved plate (PRD F4, FR-4.1).
  final VoidCallback? onAnotherPlate;

  /// "Choose a plate", for a child who refused before (PRD F4, FR-4.16).
  final VoidCallback? onChoosePlate;

  /// Below this height the avatar moves beside the name, so that two buttons
  /// still fit at full size on a small tablet (PRD F4, NFR-4.2).
  static const double _compactBelow = 232;

  @override
  Widget build(BuildContext context) {
    final style = StatusStyle.of(progress);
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
              // a large card. Base content, with two buttons, is about
              // 232x280 dp, or 190x280 dp in the compact form.
              final compact = box.maxHeight < _compactBelow;
              final s = math
                  .min(
                    box.maxHeight / (compact ? 190 : _compactBelow),
                    box.maxWidth / 280,
                  )
                  .clamp(1.0, 1.6);
              final avatar = CircleAvatar(
                radius: (compact ? 20 : 24) * s,
                backgroundColor: scheme.primaryContainer,
                child: Text(
                  child.initial,
                  style: TextStyle(
                    fontSize: 22 * s,
                    color: scheme.onPrimaryContainer,
                  ),
                ),
              );
              final name = Text(
                child.name,
                style: TextStyle(fontSize: 20 * s, fontWeight: FontWeight.w600),
              );
              // Still scales down on short screens (a phone in landscape).
              return FittedBox(
                fit: BoxFit.scaleDown,
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    if (compact)
                      Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          avatar,
                          SizedBox(width: 8 * s),
                          name,
                        ],
                      )
                    else ...[
                      avatar,
                      SizedBox(height: 6 * s),
                      name,
                    ],
                    SizedBox(height: 4 * s),
                    _StatusChip(
                      style: style,
                      label: statusLabel(progress),
                      scale: s,
                    ),
                    if (progress.canStartAfter) ...[
                      SizedBox(height: 8 * s),
                      _buttons(s, gap: (compact ? 8 : 12) * s),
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

  /// One or two staff buttons of equal width, [gap] apart.
  Widget _buttons(double s, {required double gap}) {
    final style = FilledButton.styleFrom(
      minimumSize: Size(0, AppTheme.minStaffButton * s),
      padding: EdgeInsets.symmetric(horizontal: 24 * s),
      textStyle: TextStyle(fontSize: 15 * s, fontWeight: FontWeight.w600),
    );
    return IntrinsicWidth(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (progress.canStartExtraRound) ...[
            FilledButton.icon(
              onPressed: onAnotherPlate,
              style: style,
              // The request is said aloud (FR-4.15).
              icon: Icon(Icons.volume_up, size: 20 * s),
              label: const Text('עוד צלחת'),
            ),
            SizedBox(height: gap),
          ],
          if (progress.canChooseFirstPlate) ...[
            FilledButton(
              onPressed: onChoosePlate,
              style: style,
              child: const Text('בחירת צלחת'),
            ),
            SizedBox(height: gap),
          ],
          FilledButton.tonal(
            onPressed: onFinishEating,
            style: style,
            child: const Text('סיום אכילה ← שטיפת ידיים'),
          ),
        ],
      ),
    );
  }
}

/// Status text of the card. An extra round has its own label, and a saved one
/// shows its number (PRD F4, FR-4.6, FR-4.13).
String statusLabel(ChildMealProgress p) {
  if (p.inExtraRound) return 'בסבב נוסף';
  if (p.status == MealProgressStatus.chose && p.round > 1) {
    return '${p.status.labelHe} · סבב ${p.round}';
  }
  return p.status.labelHe;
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

  static const StatusStyle _extraRound = StatusStyle(
    Icons.add_circle_outline,
    Color(0xFFE9E3F1),
    Color(0xFF54407A),
  );

  static StatusStyle of(ChildMealProgress progress) =>
      progress.inExtraRound ? _extraRound : _ofStatus(progress.status);

  static StatusStyle _ofStatus(MealProgressStatus status) => switch (status) {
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
