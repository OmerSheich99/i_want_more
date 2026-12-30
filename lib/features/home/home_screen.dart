import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/app_routes.dart';
import '../../core/app_theme.dart';
import '../../core/utils/date_key.dart';
import '../../core/widgets/big_nav_button.dart';
import '../../data/menu_repository.dart';
import '../../models/meal_type.dart';
import '../menu/daily_menu_screen.dart';

/// Staff home (PRD v1.0 screen S02): entry point to the meal flow, the kitchen
/// and today's menu (PRD F6, FR-6.1). Reminds of a missing menu (FR-6.7).
class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  late final AppLifecycleListener _lifecycle;

  /// The day of the last entry: the app started, or came back on a new day.
  late String _entryDay;

  /// The alert of this entry was not shown yet. It waits here while another
  /// screen is open, so it never appears in child mode (AC-6.25).
  bool _alertPending = true;

  /// Today's meals without a menu.
  List<MealType> _missing = const [];

  String get _today => dateKey(context.read<Clock>()());

  @override
  void initState() {
    super.initState();
    _entryDay = _today;
    _lifecycle = AppLifecycleListener(onResume: _onResume);
    _refresh();
  }

  @override
  void dispose() {
    _lifecycle.dispose();
    super.dispose();
  }

  void _onResume() {
    if (_today != _entryDay) {
      _entryDay = _today;
      _alertPending = true;
    }
    _refresh();
  }

  /// Reads which menus are missing, and shows the alert if it is due.
  Future<void> _refresh() async {
    final menus = context.read<MenuRepository>();
    final today = _today;
    final missing = [
      for (final type in MealType.values)
        if (await menus.menuOf(today, type) == null) type,
    ];
    if (!mounted) return;
    setState(() => _missing = missing);
    if (!_alertPending || !_isCurrent) return;
    _alertPending = false;
    if (missing.isEmpty) return;
    if (await _alert(missing)) {
      await _openMenu(missing.first);
    } else if (mounted) {
      // The day may have changed while the alert was open.
      await _refresh();
    }
  }

  bool get _isCurrent => ModalRoute.of(context)?.isCurrent ?? true;

  Future<bool> _alert(List<MealType> missing) async =>
      await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
          title: const Text('עוד לא הוגדר תפריט להיום'),
          content: Text(
            'חסר: ${_names(missing)}',
            style: const TextStyle(fontSize: 18),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context, false),
              style: TextButton.styleFrom(minimumSize: const Size(48, 48)),
              child: const Text('אחר כך'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(context, true),
              child: const Text('להגדיר עכשיו'),
            ),
          ],
        ),
      ) ??
      false;

  static String _names(List<MealType> types) =>
      types.map((t) => t.labelHe).join(', ');

  Future<void> _openMenu([MealType? type]) =>
      _open(AppRoutes.dailyMenu, DailyMenuArgs(type: type));

  /// Every way out of home goes through here, so coming back always reads the
  /// menus again and shows an alert that waited.
  Future<void> _open(String route, [Object? args]) async {
    if (!mounted || !_isCurrent) return; // double tap
    await Navigator.pushNamed(context, route, arguments: args);
    if (mounted) await _refresh();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('אני רוצה עוד')),
      body: SafeArea(
        top: false,
        child: Column(
          children: [
            // Keeps its height when nothing is missing: the buttons stay.
            SizedBox(
              height: AppTheme.minStaffButton,
              child: _missing.isEmpty ? null : _missingLine(),
            ),
            Expanded(
              child: Center(
                // Scrolls only on a phone, where the buttons take two rows.
                child: SingleChildScrollView(
                  child: Wrap(
                    spacing: 32,
                    runSpacing: 32,
                    alignment: WrapAlignment.center,
                    children: [
                      BigNavButton(
                        icon: Icons.restaurant,
                        label: 'ארוחה',
                        onTap: () => _open(AppRoutes.mealType),
                      ),
                      BigNavButton(
                        icon: Icons.soup_kitchen,
                        label: 'מטבח',
                        onTap: () => _open(AppRoutes.kitchen),
                      ),
                      BigNavButton(
                        icon: Icons.menu_book,
                        label: 'תפריט היום',
                        onTap: _openMenu,
                      ),
                    ],
                  ),
                ),
              ),
            ),
            const SizedBox(height: AppTheme.minStaffButton),
          ],
        ),
      ),
    );
  }

  /// Stays as long as a menu is missing; a tap opens the first one (FR-6.7).
  Widget _missingLine() {
    final scheme = Theme.of(context).colorScheme;
    return TextButton.icon(
      onPressed: () => _openMenu(_missing.first),
      style: TextButton.styleFrom(
        minimumSize: const Size(48, AppTheme.minStaffButton),
        backgroundColor: scheme.secondaryContainer,
        foregroundColor: scheme.onSecondaryContainer,
        textStyle: const TextStyle(fontSize: 18, fontWeight: FontWeight.w600),
      ),
      icon: const Icon(Icons.info_outline),
      label: Text('חסר תפריט להיום: ${_names(_missing)}'),
    );
  }
}
