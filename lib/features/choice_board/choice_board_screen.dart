import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/app_theme.dart';
import '../../core/services/tts_service.dart';
import '../../data/food_repository.dart';
import '../../models/board_item.dart';
import '../handwash/widgets/staff_exit_button.dart';
import '../meal/meal_controller.dart';
import 'board_controller.dart';
import 'widgets/food_tile.dart';
import 'widgets/plate_view.dart';

/// S05 · Choice board of one child, in child mode (PRD F2, FR-2.1 – FR-2.9,
/// FR-2.12; PRD F4, FR-4.3 – FR-4.5, FR-4.7; PRD F6, FR-6.10). The 3x3 board is on the right (start of the RTL row), the plate
/// and "done" on the left.
class ChoiceBoardScreen extends StatefulWidget {
  const ChoiceBoardScreen({super.key, required this.childId});

  final String childId;

  static const double _gap = 12;

  @override
  State<ChoiceBoardScreen> createState() => _ChoiceBoardScreenState();
}

class _ChoiceBoardScreenState extends State<ChoiceBoardScreen> {
  // Read once in initState: dispose() must not look up providers (the
  // widget is already detached then).
  late final MealController _meal;
  late final TtsService _tts;
  late final BoardController _board;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _meal = context.read<MealController>();
    _tts = context.read<TtsService>();
    _board = BoardController.forChild(
      context.read<FoodRepository>(),
      widget.childId,
      _meal.served,
    );
  }

  @override
  void dispose() {
    _board.dispose();
    super.dispose();
  }

  void _onFoodTap(int slot) {
    final food = _board.slots[slot];
    if (food == null) return; // empty slot: nothing, no sound (AC-2.7)
    final result = _board.tapFood(food);
    if (result != FoodTapResult.ignored) _tts.speak(food.nameHe);
  }

  /// Stops the board's speech and goes back. The speech is stopped here and
  /// not in dispose(), which runs only after the closing animation and could
  /// cut off a new "another plate" said meanwhile on S03 (PRD F4, FR-4.15).
  void _leave() {
    _tts.stop();
    Navigator.pop(context);
  }

  Future<void> _onDone() async {
    if (_saving) return; // double tap (AC-2.15)
    final extraRound = _meal.progressOf(widget.childId).inExtraRound;
    final empty = _board.plateIsEmpty;
    // With nothing to choose from, an empty plate is not a refusal: go back
    // without asking and without saving (PRD F6, FR-6.10).
    final noFood = _board.hasNoFood;
    if (empty && !noFood) {
      if (!await _confirmEmptyPlate(extraRound: extraRound)) return;
    }
    if (!mounted) return;
    setState(() => _saving = true);
    if (empty && extraRound) {
      await _meal.cancelExtraRound(widget.childId);
    } else if (!noFood) {
      await _meal.saveChoice(widget.childId, _board.quantities);
    }
    if (mounted) _leave();
  }

  /// Empty plate: staff confirms "does not want to eat" (FR-2.8), or, in an
  /// extra round, ending it without another plate (PRD F4, FR-4.5).
  Future<bool> _confirmEmptyPlate({required bool extraRound}) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('הצלחת ריקה'),
        content: Text(
          extraRound ? 'לסיים בלי עוד צלחת?' : "לשמור 'לא רוצה לאכול'?",
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('חזרה ללוח'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: Text(extraRound ? 'כן, לסיים' : 'כן, לשמור'),
          ),
        ],
      ),
    );
    return ok ?? false;
  }

  void _onStaffAction(StaffExitAction action) {
    // FR-2.9, FR-4.7: leave without saving; the child stays "at the meal",
    // or in the open extra round.
    if (action == StaffExitAction.backToList) _leave();
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: false, // child mode: system back is blocked (AC-2.11)
      child: Scaffold(
        body: SafeArea(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: ListenableBuilder(
              listenable: _board,
              builder: (context, _) => Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Expanded(flex: 3, child: _buildBoard()),
                  const SizedBox(width: 24),
                  Expanded(flex: 2, child: _buildPlateColumn()),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildBoard() {
    const gap = ChoiceBoardScreen._gap;
    const n = BoardItem.size;
    return LayoutBuilder(
      builder: (context, box) {
        // Square tiles as large as the space allows (≥ 120 dp on a tablet).
        final tile = math.max(
          0.0,
          math.min(box.maxWidth, box.maxHeight) / n - gap * (n - 1) / n,
        );
        return Center(
          child: SizedBox(
            width: tile * n + gap * (n - 1),
            height: tile * n + gap * (n - 1),
            child: Column(
              children: [
                for (var row = 0; row < n; row++) ...[
                  if (row > 0) const SizedBox(height: gap),
                  SizedBox(
                    height: tile,
                    child: Row(
                      children: [
                        for (var col = 0; col < n; col++) ...[
                          if (col > 0) const SizedBox(width: gap),
                          SizedBox(width: tile, child: _slot(row * n + col)),
                        ],
                      ],
                    ),
                  ),
                ],
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _slot(int index) {
    final food = _board.slots[index];
    if (food == null) return const EmptySlot();
    return FoodTile(
      key: ValueKey('food_${food.id}'),
      food: food,
      selected: _board.isOnPlate(food.id),
      onTap: () => _onFoodTap(index),
    );
  }

  Widget _buildPlateColumn() {
    return Column(
      children: [
        Align(
          alignment: AlignmentDirectional.centerEnd,
          child: StaffExitButton(onAction: _onStaffAction, showSkip: false),
        ),
        const SizedBox(height: 8),
        Expanded(
          child: PlateView(entries: _board.plate, onRemove: _board.removeOne),
        ),
        const SizedBox(height: 12),
        SizedBox(
          width: 240,
          height: AppTheme.minChildTile,
          child: FilledButton(
            onPressed: _saving ? null : _onDone,
            style: FilledButton.styleFrom(
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(24),
              ),
              textStyle: const TextStyle(
                fontSize: 34,
                fontWeight: FontWeight.w700,
              ),
            ),
            child: const Text('סיימתי'),
          ),
        ),
      ],
    );
  }
}
