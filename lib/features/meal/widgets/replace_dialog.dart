import 'package:flutter/material.dart';

import '../../../models/food.dart';
import '../../../models/selection.dart';
import 'select_button.dart';

/// What staff chose in the replacement dialog.
typedef Replacement = ({ReplaceReason reason, String foodId, int quantity});

/// Asks why [foodName] is replaced and by what (PRD F5, FR-5.7, FR-5.8).
/// [options] are the foods to choose from, in board order. Returns null when
/// cancelled: nothing changes.
Future<Replacement?> askReplacement(
  BuildContext context, {
  required String foodName,
  required List<Food> options,
}) => showDialog<Replacement>(
  context: context,
  builder: (_) => _ReplaceDialog(foodName: foodName, options: options),
);

class _ReplaceDialog extends StatefulWidget {
  const _ReplaceDialog({required this.foodName, required this.options});

  final String foodName;
  final List<Food> options;

  @override
  State<_ReplaceDialog> createState() => _ReplaceDialogState();
}

class _ReplaceDialogState extends State<_ReplaceDialog> {
  static const int _maxQuantity = 3;

  ReplaceReason? _reason;
  String? _foodId;
  int _quantity = 1;

  void _confirm(ReplaceReason reason, String foodId) {
    // The second tap of a double tap finds the dialog already closing; it must
    // not close the screen under it (AC-5.22).
    if (ModalRoute.of(context)?.isCurrent != true) return;
    Navigator.pop(context, (
      reason: reason,
      foodId: foodId,
      quantity: _quantity,
    ));
  }

  @override
  Widget build(BuildContext context) {
    final reason = _reason;
    final foodId = _foodId;
    return AlertDialog(
      title: Text('במקום ${widget.foodName}'),
      scrollable: true,
      content: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _group('סיבה', [
            for (final r in ReplaceReason.values)
              SelectButton(
                label: r.labelHe,
                selected: r == reason,
                onPressed: () => setState(() => _reason = r),
              ),
          ]),
          if (widget.options.isEmpty)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 12),
              child: Text(
                'אין מאכל אחר בתפריט',
                style: TextStyle(fontSize: 18),
              ),
            )
          else
            _group('מאכל', [
              for (final f in widget.options)
                SelectButton(
                  label: f.nameHe,
                  selected: f.id == foodId,
                  onPressed: () => setState(() => _foodId = f.id),
                ),
            ]),
          _group('כמות', [
            for (var q = 1; q <= _maxQuantity; q++)
              SelectButton(
                label: '×$q',
                textDirection: TextDirection.ltr,
                selected: q == _quantity,
                onPressed: () => setState(() => _quantity = q),
              ),
          ]),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          style: TextButton.styleFrom(minimumSize: const Size(48, 48)),
          child: const Text('ביטול'),
        ),
        FilledButton(
          onPressed: reason == null || foodId == null
              ? null
              : () => _confirm(reason, foodId),
          child: const Text('אישור'),
        ),
      ],
    );
  }

  Widget _group(String title, List<Widget> options) => Padding(
    padding: const EdgeInsets.only(bottom: 10),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          title,
          style: const TextStyle(fontSize: 15, color: Color(0xFF666666)),
        ),
        const SizedBox(height: 4),
        Wrap(spacing: 8, runSpacing: 8, children: options),
      ],
    ),
  );
}
