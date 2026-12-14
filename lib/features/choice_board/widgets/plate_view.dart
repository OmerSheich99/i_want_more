import 'package:flutter/material.dart';

import '../board_controller.dart';

/// "My plate": each chosen food once, with its quantity when above 1.
/// Tapping a food removes it once (PRD F2, FR-2.6).
class PlateView extends StatelessWidget {
  const PlateView({super.key, required this.entries, required this.onRemove});

  final List<PlateEntry> entries;
  final ValueChanged<String> onRemove;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(28),
        border: Border.all(color: scheme.outlineVariant),
      ),
      child: Column(
        children: [
          const Text(
            'הצלחת שלי',
            style: TextStyle(fontSize: 20, fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 8),
          Expanded(
            child: SingleChildScrollView(
              child: Wrap(
                alignment: WrapAlignment.center,
                spacing: 10,
                runSpacing: 10,
                children: [
                  for (final e in entries)
                    _PlateItem(entry: e, onTap: () => onRemove(e.food.id)),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _PlateItem extends StatelessWidget {
  const _PlateItem({required this.entry, required this.onTap});

  final PlateEntry entry;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final qty = entry.quantity > 1 ? ' ×${entry.quantity}' : '';
    return Semantics(
      label: 'בצלחת: ${entry.food.nameHe}$qty',
      button: true,
      excludeSemantics: true,
      child: Material(
        color: scheme.primaryContainer,
        borderRadius: BorderRadius.circular(16),
        child: InkWell(
          borderRadius: BorderRadius.circular(16),
          onTap: onTap,
          child: ConstrainedBox(
            constraints: const BoxConstraints(minWidth: 96, minHeight: 64),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(entry.food.icon, size: 26, color: scheme.primary),
                  Text(
                    entry.food.nameHe,
                    style: const TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  if (entry.quantity > 1)
                    // "×2" kept left-to-right inside the RTL layout.
                    Text(
                      '×${entry.quantity}',
                      textDirection: TextDirection.ltr,
                      style: const TextStyle(fontSize: 16),
                    ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
