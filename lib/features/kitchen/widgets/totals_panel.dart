import 'package:flutter/material.dart';

import '../../../core/utils/quantity_text.dart';
import '../meal_summary.dart';
import 'dashboard_panel.dart';

/// "Total to prepare": one large line per food, readable at a glance from
/// about a metre away (PRD F3, FR-3.3, NFR-3.2). A food also chosen in an
/// extra round, or as a replacement, says how many of the total that is
/// (PRD F4, FR-4.10; PRD F5, FR-5.13).
class TotalsPanel extends StatelessWidget {
  const TotalsPanel({super.key, required this.totals});

  final List<FoodTotal> totals;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return DashboardPanel(
      title: 'סה"כ להכנה',
      child: totals.isEmpty
          ? const Center(
              child: Text(
                'עוד לא נבחרו מאכלים',
                style: TextStyle(fontSize: 20, color: Color(0xFF666666)),
              ),
            )
          : ListView.separated(
              itemCount: totals.length,
              separatorBuilder: (_, _) => const SizedBox(height: 10),
              itemBuilder: (context, i) {
                final t = totals[i];
                final parts = [
                  if (t.extraQuantity > 0) ('מזה בסבב נוסף', t.extraQuantity),
                  if (t.replacementQuantity > 0)
                    ('מזה בהחלפה', t.replacementQuantity),
                ];
                return Semantics(
                  label: [
                    'להכנה: ${t.food.nameHe} ×${t.quantity}',
                    for (final (text, q) in parts) '$text ×$q',
                  ].join(', '),
                  excludeSemantics: true,
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 8,
                    ),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(color: scheme.outlineVariant),
                    ),
                    child: Row(
                      children: [
                        Icon(t.food.icon, size: 36, color: scheme.primary),
                        const SizedBox(width: 14),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                t.food.nameHe,
                                style: const TextStyle(
                                  fontSize: 28,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                              for (final (text, q) in parts)
                                Text(
                                  '$text ${timesLtr(q)}',
                                  style: const TextStyle(
                                    fontSize: 17,
                                    color: Color(0xFF54407A),
                                  ),
                                ),
                            ],
                          ),
                        ),
                        // "×3" kept left-to-right inside the RTL layout.
                        Text(
                          '×${t.quantity}',
                          textDirection: TextDirection.ltr,
                          style: const TextStyle(
                            fontSize: 34,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ],
                    ),
                  ),
                );
              },
            ),
    );
  }
}
