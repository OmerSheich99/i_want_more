import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/utils/date_key.dart';
import '../../data/child_repository.dart';
import '../../data/food_repository.dart';
import '../../data/meal_repository.dart';
import '../../data/menu_repository.dart';
import '../../models/board_item.dart';
import '../../models/meal_type.dart';
import '../meal/meal_controller.dart';
import 'daily_menu_controller.dart';
import 'widgets/meal_tab.dart';
import 'widgets/menu_food_tile.dart';

/// What the menu screen shows first.
class DailyMenuArgs {
  const DailyMenuArgs({this.type, this.date});

  /// The meal to show; null: the open meal opened last, or breakfast.
  final MealType? type;

  /// The day of the active meal; null: today (FR-6.2).
  final String? date;
}

/// S12 · Today's menu, a staff screen (PRD F6, FR-6.1 – FR-6.4, FR-6.6,
/// FR-6.8, FR-6.14, FR-6.15): the foods of each meal, in the same places as on
/// the child's board, and marking a food "sold out" while the meal is open.
class DailyMenuScreen extends StatefulWidget {
  const DailyMenuScreen({super.key, this.args = const DailyMenuArgs()});

  final DailyMenuArgs args;

  @override
  State<DailyMenuScreen> createState() => _DailyMenuScreenState();
}

class _DailyMenuScreenState extends State<DailyMenuScreen> {
  static const double _gap = 10;

  late final DailyMenuController _menu;
  late final AppLifecycleListener _lifecycle;

  /// The last tap tried to remove the last food (FR-6.4).
  bool _lastFoodMessage = false;

  @override
  void initState() {
    super.initState();
    _menu = DailyMenuController(
      menuRepository: context.read<MenuRepository>(),
      mealRepository: context.read<MealRepository>(),
      foodRepository: context.read<FoodRepository>(),
      childRepository: context.read<ChildRepository>(),
      onServedChanged: context.read<MealController>().updateServed,
      initialType: widget.args.type,
      fixedDate: widget.args.date,
      clock: context.read<Clock>(),
    )..load();
    _lifecycle = AppLifecycleListener(onResume: _menu.refreshDay);
  }

  @override
  void dispose() {
    _lifecycle.dispose();
    _menu.dispose();
    super.dispose();
  }

  void _select(MealType type) {
    setState(() => _lastFoodMessage = false);
    _menu.select(type);
  }

  void _tap(String foodId) {
    final result = _menu.tapFood(foodId);
    if (result == MenuTapResult.ignored) return;
    setState(() => _lastFoodMessage = result == MenuTapResult.lastFood);
  }

  Future<void> _copy() async {
    if (ModalRoute.of(context)?.isCurrent != true) return; // double tap
    if (_menu.copyReplaces && !await _confirmReplace()) return;
    if (!mounted) return;
    setState(() => _lastFoodMessage = false);
    _menu.copyPrevious();
  }

  Future<bool> _confirmReplace() async =>
      await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
          title: const Text('להחליף את התפריט של היום?'),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context, false),
              style: TextButton.styleFrom(minimumSize: const Size(48, 48)),
              child: const Text('ביטול'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(context, true),
              child: const Text('כן, להחליף'),
            ),
          ],
        ),
      ) ??
      false;

  @override
  Widget build(BuildContext context) {
    final foods = context.read<FoodRepository>();
    return ListenableBuilder(
      listenable: _menu,
      builder: (context, _) => Scaffold(
        appBar: AppBar(
          title: Text(
            _menu.loaded
                ? 'תפריט היום · ${dayMonth(_menu.date)}'
                : 'תפריט היום',
          ),
        ),
        body: !_menu.loaded
            ? const SizedBox.shrink()
            : SafeArea(
                top: false,
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
                  child: Column(
                    children: [
                      Row(
                        children: [
                          for (final type in MealType.values) ...[
                            if (type != MealType.values.first)
                              const SizedBox(width: _gap),
                            Expanded(
                              child: MealTab(
                                label: type.labelHe,
                                state: _stateText(type),
                                selected: type == _menu.type,
                                onTap: () => _select(type),
                              ),
                            ),
                          ],
                        ],
                      ),
                      for (var row = 0; row < BoardItem.size; row++) ...[
                        const SizedBox(height: _gap),
                        Expanded(child: _row(foods, row)),
                      ],
                      const SizedBox(height: 8),
                      _bottom(context),
                    ],
                  ),
                ),
              ),
      ),
    );
  }

  /// FR-6.15.
  String _stateText(MealType type) {
    if (_menu.isServing(type)) return 'פתוחה';
    return switch (_menu.foodCountOf(type)) {
      0 => 'לא הוגדר',
      1 => 'מאכל אחד',
      final n => '$n מאכלים',
    };
  }

  /// One row of the board, in the child's fixed positions (NFR-6.2).
  Widget _row(FoodRepository foods, int row) {
    final ids = foods.boardOrder;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (var col = 0; col < BoardItem.size; col++) ...[
          if (col > 0) const SizedBox(width: _gap),
          Expanded(
            child: switch (foods.foodById(ids[row * BoardItem.size + col])) {
              null => const SizedBox.shrink(),
              final food => MenuFoodTile(
                key: ValueKey('menu_${food.id}'),
                food: food,
                state: _menu.stateOf(food.id),
                onTap: () => _tap(food.id),
              ),
            },
          ),
        ],
      ],
    );
  }

  /// Messages, and "copy" or, in an open meal, what a tap does (FR-6.6).
  Widget _bottom(BuildContext context) {
    final without = _menu.childrenWithoutFood;
    final previous = _menu.previous;
    const message = TextStyle(fontSize: 16, fontWeight: FontWeight.w600);
    return ConstrainedBox(
      constraints: const BoxConstraints(minHeight: 48),
      child: Row(
        children: [
          Expanded(
            child: Semantics(
              liveRegion: true,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (_lastFoodMessage)
                    const Text('צריך לפחות מאכל אחד בתפריט', style: message),
                  if (without.isNotEmpty)
                    Text(
                      'אין אף מאכל ל: ${without.map((c) => c.name).join(', ')}',
                      style: message,
                    ),
                ],
              ),
            ),
          ),
          const SizedBox(width: 12),
          if (_menu.isServing(_menu.type))
            const Text(
              'לחיצה על מאכל בתפריט ← "נגמר"\nלחיצה נוספת ← חזרה ללוח',
              style: TextStyle(fontSize: 15),
            )
          else
            FilledButton.tonalIcon(
              onPressed: previous == null ? null : _copy,
              icon: const Icon(Icons.copy),
              label: Text(
                previous == null
                    ? 'העתקה מהיום הקודם'
                    : 'העתקה מיום ${dayMonth(previous.date)}',
              ),
            ),
        ],
      ),
    );
  }
}
