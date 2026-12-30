import 'package:flutter/material.dart';

import '../../../models/food.dart';
import '../daily_menu_controller.dart';

/// One food on the menu screen. Its state always has a text and an icon, so
/// colour is not the only sign (PRD F6, FR-6.3, FR-6.8, NFR-6.6).
class MenuFoodTile extends StatelessWidget {
  const MenuFoodTile({
    super.key,
    required this.food,
    required this.state,
    required this.onTap,
  });

  final Food food;
  final MenuFoodState state;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final (text, icon) = switch (state) {
      MenuFoodState.onMenu => ('בתפריט', Icons.check),
      MenuFoodState.notToday => ('לא היום', null),
      MenuFoodState.soldOut => ('נגמר', Icons.block),
    };
    final onMenu = state == MenuFoodState.onMenu;
    final pale = state == MenuFoodState.notToday;
    final color = pale ? const Color(0xFF6B6B6B) : scheme.onSurface;
    return Semantics(
      label: '${food.nameHe}, $text',
      button: true,
      excludeSemantics: true,
      child: Material(
        color: onMenu
            ? scheme.primaryContainer
            : pale
            ? Colors.transparent
            : Colors.white,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: BorderSide(
            color: onMenu
                ? scheme.primary
                : pale
                ? scheme.outlineVariant
                : scheme.onSurface,
            width: pale ? 1 : 2,
          ),
        ),
        child: InkWell(
          borderRadius: BorderRadius.circular(16),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.all(6),
            child: Column(
              children: [
                Expanded(
                  child: FittedBox(
                    child: Icon(
                      food.icon,
                      color: pale ? const Color(0xFFB0B0B0) : scheme.primary,
                    ),
                  ),
                ),
                FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(
                    food.nameHe,
                    style: TextStyle(
                      fontSize: 20,
                      height: 1.2,
                      fontWeight: FontWeight.w700,
                      color: color,
                    ),
                  ),
                ),
                FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      if (icon != null) ...[
                        Icon(icon, size: 18, color: color),
                        const SizedBox(width: 4),
                      ],
                      Text(
                        text,
                        style: TextStyle(
                          fontSize: 16,
                          height: 1.2,
                          fontWeight: pale ? FontWeight.w400 : FontWeight.w600,
                          color: color,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
