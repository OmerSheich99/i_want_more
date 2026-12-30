import 'package:flutter/material.dart';

/// One of the three meals at the top of the menu screen, with the state of its
/// menu (PRD F6, FR-6.2, FR-6.15).
class MealTab extends StatelessWidget {
  const MealTab({
    super.key,
    required this.label,
    required this.state,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final String state;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Semantics(
      selected: selected,
      button: true,
      child: Material(
        color: selected ? scheme.primaryContainer : Colors.white,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12),
          side: BorderSide(
            color: selected ? scheme.primary : scheme.outline,
            width: selected ? 2.5 : 1,
          ),
        ),
        child: InkWell(
          borderRadius: BorderRadius.circular(12),
          onTap: onTap,
          child: SizedBox(
            height: 56,
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Text(
                  label,
                  style: TextStyle(
                    fontSize: 18,
                    height: 1.2,
                    fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                  ),
                ),
                Text(state, style: const TextStyle(fontSize: 14, height: 1.2)),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
