import 'package:flutter/material.dart';

import '../../../core/app_theme.dart';
import '../../../core/utils/date_key.dart';
import '../../../core/utils/quantity_text.dart';
import '../../../data/food_repository.dart';
import '../../../models/saved_plate.dart';
import '../../../models/selection.dart';
import 'select_button.dart';

/// One food on S06 (PRD F5, FR-5.3, FR-5.4, FR-5.7, FR-5.10, FR-5.11): what it is, how much of
/// it was eaten, or why and when it was replaced.
class PlateItemRow extends StatelessWidget {
  const PlateItemRow({
    super.key,
    required this.item,
    required this.foods,
    required this.onAmount,
    required this.onReplace,
    this.onUndo,
  });

  final PlateItem item;
  final FoodRepository foods;
  final ValueChanged<AmountEaten> onAmount;
  final VoidCallback onReplace;

  /// Undoes the replacement that brought this food; null when it cannot be
  /// undone, and then there is no button (FR-5.11).
  final VoidCallback? onUndo;

  static final ButtonStyle _actionStyle = ButtonStyle(
    minimumSize: const WidgetStatePropertyAll(
      Size(AppTheme.minStaffButton, AppTheme.minStaffButton),
    ),
    padding: const WidgetStatePropertyAll(EdgeInsets.symmetric(horizontal: 10)),
    textStyle: const WidgetStatePropertyAll(
      TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
    ),
  );

  String _name(Selection s) =>
      foods.foodById(s.foodId)?.nameHe ?? 'מאכל לא מוכר';

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final s = item.selection;
    final replaces = item.replaces;
    final replaced = s.isReplaced;
    const muted = Color(0xFF666666);
    final details = [
      if (replaces != null) 'במקום ${_name(replaces)}',
      if (item.isUndocumented) 'לא תועד',
    ].join(' · ');
    return Container(
      constraints: const BoxConstraints(minHeight: 68),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: replaced ? const Color(0xFFF4F4F4) : Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: scheme.outlineVariant),
      ),
      child: Row(
        children: [
          Icon(
            foods.foodById(s.foodId)?.icon ?? Icons.restaurant,
            size: 32,
            color: replaced ? muted : scheme.primary,
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  s.quantity > 1
                      ? '${_name(s)} ${timesLtr(s.quantity)}'
                      : _name(s),
                  style: TextStyle(
                    fontSize: 20,
                    fontWeight: replaced ? FontWeight.w500 : FontWeight.w700,
                    color: replaced ? muted : null,
                    decoration: replaced ? TextDecoration.lineThrough : null,
                  ),
                ),
                if (details.isNotEmpty)
                  Text(
                    details,
                    style: const TextStyle(fontSize: 15, color: muted),
                  ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          if (replaced)
            Text(
              [
                s.replaceReason?.labelHe ?? 'הוחלף',
                if (item.replacedAt case final at?) hourMinute(at),
              ].join(' · '),
              style: const TextStyle(fontSize: 16, color: muted),
            )
          else ...[
            for (final a in AmountEaten.values) ...[
              if (a != AmountEaten.values.first) const SizedBox(width: 8),
              SelectButton(
                label: a.labelHe,
                selected: s.amountEaten == a,
                width: 84,
                onPressed: () => onAmount(a),
              ),
            ],
            // The place of "undo" is always kept: when it disappears nothing
            // moves under the finger, and "replace" stays away from the
            // amounts (NFR-5.3).
            const SizedBox(width: 16),
            SizedBox(
              width: 136,
              child: onUndo == null
                  ? null
                  : FilledButton.tonal(
                      onPressed: onUndo,
                      style: _actionStyle,
                      child: const _FitText('ביטול החלפה'),
                    ),
            ),
            const SizedBox(width: 8),
            SizedBox(
              width: 92,
              child: OutlinedButton(
                onPressed: onReplace,
                style: _actionStyle,
                child: const _FitText('החלפה'),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

/// Text of a fixed-width button; shrinks if it does not fit.
class _FitText extends StatelessWidget {
  const _FitText(this.text);

  final String text;

  @override
  Widget build(BuildContext context) =>
      FittedBox(fit: BoxFit.scaleDown, child: Text(text));
}
