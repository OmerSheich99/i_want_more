import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/app_routes.dart';
import '../../core/app_theme.dart';
import '../../core/services/tts_service.dart';
import '../../models/child.dart';
import '../../models/handwash_step.dart';
import '../handwash/handwash_screen.dart';
import '../menu/daily_menu_screen.dart';
import 'meal_controller.dart';
import 'widgets/child_card.dart';
import 'widgets/close_meal_dialog.dart';
import 'widgets/document_reminder_dialog.dart';

/// S03 · Children of the active meal (PRD F1, FR-1.3, FR-1.4, FR-1.11, FR-1.16;
/// PRD F3, FR-3.7, FR-3.8: closing the meal; PRD F4, FR-4.1, FR-4.2, FR-4.6,
/// FR-4.8, FR-4.15, FR-4.16: another plate; PRD F5, FR-5.1, FR-5.5, FR-5.15:
/// documenting how much was eaten; PRD F6, FR-6.1: the menu of this meal).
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
        actions: [
          FilledButton.tonalIcon(
            onPressed: () => _open(
              context,
              AppRoutes.dailyMenu,
              DailyMenuArgs(type: session.mealType, date: session.date),
            ),
            icon: const Icon(Icons.menu_book),
            label: const Text('תפריט'),
          ),
          const SizedBox(width: 12),
          Padding(
            padding: const EdgeInsetsDirectional.only(end: 8),
            child: FilledButton.tonalIcon(
              onPressed: () => _closeMeal(context, meal),
              icon: const Icon(Icons.lock_outline),
              label: const Text('סגירת ארוחה'),
            ),
          ),
        ],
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
                      // In an extra round it is the same round (FR-4.6).
                      ? _open(context, AppRoutes.choiceBoard, child.id)
                      : _open(
                          context,
                          AppRoutes.handwash,
                          HandwashArgs(
                            childId: child.id,
                            phase: HandwashPhase.before,
                          ),
                        ),
                  onAnotherPlate: () => _anotherPlate(context, meal, child.id),
                  onChoosePlate: () =>
                      _open(context, AppRoutes.choiceBoard, child.id),
                  onFinishEating: () => _finishEating(context, meal, child),
                  documented: meal.isFullyDocumented(child.id),
                  onDocument: () =>
                      _open(context, AppRoutes.childMeal, child.id),
                );
              },
            );
          },
        ),
      ),
    );
  }

  bool _isCurrent(BuildContext context) =>
      ModalRoute.of(context)?.isCurrent ?? true;

  /// Opens a child screen once: the second tap of a double tap finds this
  /// screen already covered and does nothing.
  void _open(BuildContext context, String route, Object args) {
    if (!_isCurrent(context)) return;
    Navigator.pushNamed(context, route, arguments: args);
  }

  /// FR-4.2, FR-4.15: opens an extra round, says the request aloud once and
  /// goes to the board without waiting for the speech to end.
  void _anotherPlate(
    BuildContext context,
    MealController meal,
    String childId,
  ) {
    // Checked before the round is opened: when two children's buttons are
    // tapped almost together, the second must not get a round without a board.
    if (!_isCurrent(context)) return;
    if (!meal.startExtraRound(childId)) return; // double tap (AC-4.17)
    context.read<TtsService>().speak('עוד צלחת');
    _open(context, AppRoutes.choiceBoard, childId);
  }

  /// FR-1.11, FR-5.5: the "after" handwashing, with a reminder first if some
  /// food of the child is not documented. The reminder never blocks.
  Future<void> _finishEating(
    BuildContext context,
    MealController meal,
    Child child,
  ) async {
    if (!_isCurrent(context)) return;
    if (meal.hasUndocumented(child.id)) {
      final now = await remindToDocument(context, child.name);
      if (now == null || !context.mounted) return;
      if (now) return _open(context, AppRoutes.childMeal, child.id);
    }
    _open(
      context,
      AppRoutes.handwash,
      HandwashArgs(childId: child.id, phase: HandwashPhase.after),
    );
  }

  /// FR-3.7, FR-3.8: confirm, close, and go back to the meal selection.
  Future<void> _closeMeal(BuildContext context, MealController meal) async {
    final session = meal.session;
    if (session == null) return;
    final ok = await confirmCloseMeal(
      context,
      mealType: session.mealType,
      pending: meal.pendingChildren,
      inExtraRound: meal.extraRoundChildren,
      undocumented: meal.undocumentedChildren,
    );
    if (!ok || !context.mounted) return;
    if (await meal.closeMeal() && context.mounted) Navigator.pop(context);
  }
}
