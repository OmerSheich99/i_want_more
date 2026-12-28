import 'package:flutter/material.dart';

import '../../../core/utils/date_key.dart';
import '../../../core/utils/quantity_text.dart';
import '../meal_summary.dart';
import 'dashboard_panel.dart';

/// "Per child": every saved round in the order they were chosen, then the
/// children who did not choose yet (PRD F3, FR-3.4, FR-3.5; PRD F4, FR-4.9,
/// FR-4.17).
class ChildSummaryList extends StatelessWidget {
  const ChildSummaryList({
    super.key,
    required this.choices,
    required this.pending,
  });

  final List<ChildChoice> choices;
  final List<PendingChild> pending;

  @override
  Widget build(BuildContext context) {
    return DashboardPanel(
      title: 'לפי ילד',
      child: ListView(
        children: [
          for (final c in choices) ...[
            _ChoiceRow(choice: c),
            const SizedBox(height: 8),
          ],
          if (choices.isEmpty)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 12),
              child: Text(
                'עוד אף ילד לא בחר',
                style: TextStyle(fontSize: 18, color: Color(0xFF666666)),
              ),
            ),
          if (pending.isNotEmpty) _PendingBox(pending: pending),
        ],
      ),
    );
  }
}

/// Text of a child's plate, e.g. "קציצה ×2, אורז".
///
/// With [forDisplay], "×2" is wrapped by [timesLtr]. The accessibility label
/// keeps the plain text.
String plateText(ChildChoice c, {bool forDisplay = false}) {
  if (c.refused) return 'לא רוצה לאכול';
  // Saved foods that could not be read are not a refusal.
  if (c.foods.isEmpty) return 'אין פירוט';
  String qty(int q) => forDisplay ? timesLtr(q) : '×$q';
  return c.foods
      .map(
        (f) => f.quantity > 1
            ? '${f.food.nameHe} ${qty(f.quantity)}'
            : f.food.nameHe,
      )
      .join(', ');
}

class _ChoiceRow extends StatelessWidget {
  const _ChoiceRow({required this.choice});

  final ChildChoice choice;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final c = choice;
    final meta = 'סבב ${c.round} · ${hourMinute(c.choseAt)}';
    final refusedAt = c.firstRefusedAt;
    final note = refusedAt == null
        ? null
        : 'בהתחלה לא רצה לאכול · ${hourMinute(refusedAt)}';
    return Semantics(
      label: ['${c.child.name}: ${plateText(c)}', ?note, meta].join(', '),
      excludeSemantics: true,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        // An extra round stands out calmly: a soft tint, a thicker border and
        // a bold round number, so colour is not the only sign (NFR-4.7).
        decoration: BoxDecoration(
          color: c.isExtraRound ? const Color(0xFFF1EDF7) : Colors.white,
          borderRadius: BorderRadius.circular(14),
          border: c.isExtraRound
              ? Border.all(color: const Color(0xFF54407A), width: 2)
              : Border.all(color: scheme.outlineVariant),
        ),
        child: Row(
          children: [
            CircleAvatar(
              radius: 20,
              backgroundColor: scheme.primaryContainer,
              child: Text(
                c.child.initial,
                style: const TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
            const SizedBox(width: 12),
            Text(
              c.child.name,
              style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w700),
            ),
            const SizedBox(width: 16),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    plateText(c, forDisplay: true),
                    style: TextStyle(
                      fontSize: 20,
                      color: c.refused ? const Color(0xFF6B5422) : null,
                    ),
                  ),
                  if (note != null)
                    Text(
                      note,
                      style: const TextStyle(
                        fontSize: 15,
                        color: Color(0xFF6B5422),
                      ),
                    ),
                ],
              ),
            ),
            const SizedBox(width: 12),
            Text(
              meta,
              style: c.isExtraRound
                  ? const TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w700,
                      color: Color(0xFF54407A),
                    )
                  : const TextStyle(fontSize: 15, color: Color(0xFF666666)),
            ),
          ],
        ),
      ),
    );
  }
}

class _PendingBox extends StatelessWidget {
  const _PendingBox({required this.pending});

  final List<PendingChild> pending;

  @override
  Widget build(BuildContext context) {
    final text = pending
        .map((p) => '${p.child.name} (${p.status.labelHe})')
        .join(' · ');
    return Semantics(
      label: 'עוד לא בחרו: $text',
      excludeSemantics: true,
      child: Container(
        margin: const EdgeInsets.only(top: 4),
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: const Color(0xFFF4F4F4),
          borderRadius: BorderRadius.circular(14),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'עוד לא בחרו',
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 4),
            Text(
              text,
              style: const TextStyle(fontSize: 18, color: Color(0xFF555555)),
            ),
          ],
        ),
      ),
    );
  }
}
