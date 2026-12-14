import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/app_routes.dart';
import '../../core/app_theme.dart';
import '../../models/handwash_step.dart';
import '../handwash/handwash_screen.dart';
import 'meal_controller.dart';
import 'widgets/child_card.dart';

/// S03 · Children of the active meal (PRD F1, FR-1.3, FR-1.4, FR-1.11, FR-1.16).
class MealChildrenScreen extends StatelessWidget {
  const MealChildrenScreen({super.key});

  static const int _columns = 3;
  static const double _gap = 16;

  @override
  Widget build(BuildContext context) {
    final meal = context.watch<MealController>();
    final session = meal.session;
    if (session == null) {
      // Reached without an open meal (should not happen): go back safely.
      return Scaffold(appBar: AppBar(), body: const SizedBox.shrink());
    }
    final total = meal.children.length;
    return Scaffold(
      appBar: AppBar(
        title: Text(
          '${session.mealType.labelHe} · ${meal.doneCount} מתוך $total סיימו',
        ),
      ),
      // SafeArea keeps the last row clear of the gesture bar and display cutouts.
      body: SafeArea(
        top: false,
        child: LayoutBuilder(
          builder: (context, constraints) {
            final rows = (total / _columns).ceil().clamp(1, 99);
            // Fit all rows on screen (fixed positions, no scrolling on a tablet);
            // never smaller than the minimum touch target (120 dp). Card content scales down to fit.
            final cardHeight = math.max(
              AppTheme.minChildTile,
              (constraints.maxHeight - _gap * (rows + 1)) / rows,
            );
            return GridView.builder(
              padding: const EdgeInsets.all(_gap),
              gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: _columns,
                mainAxisSpacing: _gap,
                crossAxisSpacing: _gap,
                mainAxisExtent: cardHeight,
              ),
              itemCount: total,
              itemBuilder: (context, i) {
                final child = meal.children[i];
                return ChildCard(
                  key: ValueKey(child.id),
                  child: child,
                  progress: meal.progressOf(child.id),
                  onTap: () => meal.progressOf(child.id).canOpenBoard
                      // FR-2.10: a child at the table goes back to the board.
                      ? Navigator.pushNamed(
                          context,
                          AppRoutes.choiceBoard,
                          arguments: child.id,
                        )
                      : Navigator.pushNamed(
                          context,
                          AppRoutes.handwash,
                          arguments: HandwashArgs(
                            childId: child.id,
                            phase: HandwashPhase.before,
                          ),
                        ),
                  onFinishEating: () => Navigator.pushNamed(
                    context,
                    AppRoutes.handwash,
                    arguments: HandwashArgs(
                      childId: child.id,
                      phase: HandwashPhase.after,
                    ),
                  ),
                );
              },
            );
          },
        ),
      ),
    );
  }
}
