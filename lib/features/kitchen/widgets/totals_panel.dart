import 'package:flutter/material.dart';

import '../meal_summary.dart';
import 'dashboard_panel.dart';

/// "Total to prepare": one large line per food, readable at a glance from
/// about a metre away (PRD F3, FR-3.3, NFR-3.2).
class TotalsPanel extends StatelessWidget {
  const TotalsPanel({super.key, required this.totals});

  final List<FoodQuantity> totals;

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
                return Semantics(
                  label: 'להכנה: ${t.food.nameHe} ×${t.quantity}',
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
                          child: Text(
                            t.food.nameHe,
                            style: const TextStyle(
                              fontSize: 28,
                              fontWeight: FontWeight.w700,
                            ),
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
