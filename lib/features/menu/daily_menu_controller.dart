import 'package:flutter/foundation.dart';

import '../../core/utils/date_key.dart';
import '../../data/available_foods.dart';
import '../../data/child_repository.dart';
import '../../data/food_repository.dart';
import '../../data/meal_repository.dart';
import '../../data/menu_repository.dart';
import '../../models/child.dart';
import '../../models/daily_menu.dart';
import '../../models/meal_session.dart';
import '../../models/meal_type.dart';
import '../../models/served_foods.dart';

/// How a food is shown on the menu screen (PRD F6, FR-6.3, FR-6.8).
enum MenuFoodState { onMenu, notToday, soldOut }

/// What a tap on a food did.
enum MenuTapResult {
  changed,

  /// The last food of a menu cannot be removed (FR-6.4).
  lastFood,

  /// The second tap of a double tap, or nothing is loaded yet.
  ignored,
}

/// State of the menu screen (PRD F6, FR-6.2 – FR-6.4, FR-6.6, FR-6.8, FR-6.9,
/// FR-6.12 – FR-6.15): the three menus of one day, and the foods that ran out
/// in its open meals. Every change is shown at once and then saved. Choices
/// that were already saved are never touched.
class DailyMenuController extends ChangeNotifier {
  DailyMenuController({
    required MenuRepository menuRepository,
    required MealRepository mealRepository,
    required FoodRepository foodRepository,
    required ChildRepository childRepository,
    this.onServedChanged,
    this.fixedDate,
    MealType? initialType,
    DateTime Function()? clock,
  }) : _menusRepo = menuRepository,
       _meals = mealRepository,
       _foods = foodRepository,
       _childrenRepo = childRepository,
       _type = initialType,
       _now = clock ?? DateTime.now;

  /// A second tap on the same food within this time is a double tap (FR-6.3).
  static const Duration repeatWindow = Duration(milliseconds: 500);

  final MenuRepository _menusRepo;
  final MealRepository _meals;
  final FoodRepository _foods;
  final ChildRepository _childrenRepo;
  final DateTime Function() _now;

  /// The day of the active meal, when opened from it: it stays the same after
  /// midnight. Null: the screen works on today (FR-6.2).
  final String? fixedDate;

  /// Tells the active meal about every change, at once.
  final void Function(String date, MealType type, ServedFoods served)?
  onServedChanged;

  String _date = '';
  MealType? _type;
  List<Child> _children = const [];
  Map<MealType, Set<String>> _menus = const {};
  Map<MealType, DailyMenu> _previous = const {};
  Map<MealType, MealSession> _open = const {};
  bool _loaded = false;
  ({MealType type, String foodId, DateTime at})? _lastTap;

  /// The last write; the next one waits for it, so quick taps reach the
  /// storage in the order they were made.
  Future<void> _lastWrite = Future.value();

  /// False until the first load finished.
  bool get loaded => _loaded;

  /// The day on screen, yyyy-MM-dd.
  String get date => _date;

  /// The meal on screen.
  MealType get type => _type ?? MealType.breakfast;

  Set<String> _menuOf(MealType type) => _menus[type] ?? const {};

  /// Number of foods on the menu of [type]; 0 when it is not set (FR-6.15).
  int foodCountOf(MealType type) => _menuOf(type).length;

  /// The meal is open and has a menu, so a tap means "sold out" (FR-6.8).
  /// An open meal without a menu was saved before F6 and still needs one.
  bool isServing(MealType type) =>
      _open.containsKey(type) && _menuOf(type).isNotEmpty;

  ServedFoods get _served => ServedFoods(
    menu: _menuOf(type),
    soldOut: _open[type]?.soldOutFoodIds ?? const {},
  );

  MenuFoodState stateOf(String foodId) {
    final served = _served;
    if (!served.menu.contains(foodId)) return MenuFoodState.notToday;
    return served.has(foodId) ? MenuFoodState.onMenu : MenuFoodState.soldOut;
  }

  /// The menu that "copy" brings; null when there is none (FR-6.6).
  DailyMenu? get previous => _previous[type];

  /// A copy would change foods that were already chosen today (FR-6.6).
  bool get copyReplaces =>
      _menuOf(type).isNotEmpty && !setEquals(_menuOf(type), previous?.foodIds);

  /// Children with nothing to choose in the meal on screen (FR-6.14). Empty
  /// while the menu is not set.
  List<Child> get childrenWithoutFood {
    final served = _served;
    if (served.menu.isEmpty) return const [];
    return [
      for (final c in _children)
        if (availableFoods(_foods, c.id, served).isEmpty) c,
    ];
  }

  /// Reads the three meals of the day. The first time without a chosen meal,
  /// shows the open meal that was opened last, or breakfast (FR-6.2).
  Future<void> load() async {
    await _lastWrite;
    final date = fixedDate ?? dateKey(_now());
    final children = await _childrenRepo.loadChildren();
    final menus = <MealType, Set<String>>{};
    final previous = <MealType, DailyMenu>{};
    final open = <MealType, MealSession>{};
    for (final type in MealType.values) {
      final menu = await _menusRepo.menuOf(date, type);
      if (menu != null) menus[type] = menu.foodIds;
      final last = await _menusRepo.lastMenuBefore(date, type);
      if (last != null) previous[type] = last;
      final session = await _meals.findOpenSession(date, type);
      if (session != null) open[type] = session;
    }
    _date = date;
    _children = children;
    _menus = menus;
    _previous = previous;
    _open = open;
    if (_type == null && open.isNotEmpty) {
      _type = open.values
          .reduce((a, b) => b.openedAt.isAfter(a.openedAt) ? b : a)
          .mealType;
    }
    _type ??= MealType.breakfast;
    _loaded = true;
    notifyListeners();
  }

  /// Back in the app: moves to the new day if there is one (FR-6.2).
  Future<void> refreshDay() async {
    if (fixedDate == null && dateKey(_now()) != _date) await load();
  }

  void select(MealType type) {
    if (type == this.type) return;
    _type = type;
    notifyListeners();
  }

  /// A tap on a food (FR-6.3, FR-6.4, FR-6.8). Before the meal: adds it to the
  /// menu or removes it. In an open meal: "sold out" and back, or adds a food
  /// that was not on the menu.
  MenuTapResult tapFood(String foodId) {
    if (!_loaded) return MenuTapResult.ignored;
    final now = _now();
    final last = _lastTap;
    if (last != null && last.type == type && last.foodId == foodId) {
      final since = now.difference(last.at);
      if (!since.isNegative && since < repeatWindow) {
        return MenuTapResult.ignored;
      }
    }
    _lastTap = (type: type, foodId: foodId, at: now);

    final menu = _menuOf(type);
    if (!menu.contains(foodId)) {
      _setMenu({...menu, foodId});
    } else if (isServing(type)) {
      _toggleSoldOut(foodId);
    } else if (menu.length == 1) {
      return MenuTapResult.lastFood;
    } else {
      _setMenu({...menu}..remove(foodId));
    }
    return MenuTapResult.changed;
  }

  /// Fills the meal on screen from [previous] (FR-6.6). Only the menu is
  /// copied, never "sold out" (FR-6.9). Not in a meal that is being served.
  void copyPrevious() {
    final from = previous;
    if (from == null || isServing(type)) return;
    _setMenu({...from.foodIds});
  }

  void _changed() {
    notifyListeners();
    onServedChanged?.call(_date, type, _served);
  }

  void _setMenu(Set<String> foodIds) {
    _menus = {..._menus, type: foodIds};
    _changed();
    final menu = DailyMenu(date: _date, mealType: type, foodIds: foodIds);
    _write(() => _menusRepo.saveMenu(menu));
  }

  void _toggleSoldOut(String foodId) {
    final session = _open[type]!;
    final soldOut = {...session.soldOutFoodIds};
    if (!soldOut.remove(foodId)) soldOut.add(foodId);
    _open = {..._open, type: session.copyWith(soldOutFoodIds: soldOut)};
    _changed();
    _write(
      () => _meals.updateSession(
        session.id,
        (stored) => stored.copyWith(soldOutFoodIds: soldOut),
      ),
    );
  }

  /// A failed write must not stop the ones after it.
  void _write(Future<void> Function() write) => _lastWrite = _lastWrite
      .then((_) => write())
      .catchError((Object e) => debugPrint('DailyMenuController: $e'));

  /// Completes when every change so far is saved.
  @visibleForTesting
  Future<void> get saved => _lastWrite;
}
