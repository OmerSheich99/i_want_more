import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/utils/date_key.dart';
import '../../data/child_repository.dart';
import '../../data/food_repository.dart';
import '../../data/meal_repository.dart';
import 'kitchen_controller.dart';
import 'widgets/child_summary_list.dart';
import 'widgets/meal_chips.dart';
import 'widgets/totals_panel.dart';

/// S07 · Kitchen dashboard, a staff screen (PRD F3, FR-3.1 – FR-3.6,
/// FR-3.10; PRD F5, FR-5.12, FR-5.13, FR-5.17). Read only: totals to prepare on the right, choices per child on
/// the left. A meal closed today can be chosen and is marked "נסגרה".
class KitchenDashboardScreen extends StatefulWidget {
  const KitchenDashboardScreen({super.key});

  @override
  State<KitchenDashboardScreen> createState() => _KitchenDashboardScreenState();
}

class _KitchenDashboardScreenState extends State<KitchenDashboardScreen> {
  late final KitchenController _kitchen;
  late final AppLifecycleListener _lifecycle;

  @override
  void initState() {
    super.initState();
    _kitchen = KitchenController(
      mealRepository: context.read<MealRepository>(),
      childRepository: context.read<ChildRepository>(),
      foodRepository: context.read<FoodRepository>(),
      clock: context.read<Clock>(),
    )..load();
    // FR-3.6: back from the background, show what was saved meanwhile.
    _lifecycle = AppLifecycleListener(onResume: _kitchen.load);
  }

  @override
  void dispose() {
    _lifecycle.dispose();
    _kitchen.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('דשבורד מטבח')),
      body: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
          child: ListenableBuilder(
            listenable: _kitchen,
            builder: (context, _) => _buildBody(),
          ),
        ),
      ),
    );
  }

  Widget _buildBody() {
    if (!_kitchen.loaded) return const SizedBox.shrink();
    final summary = _kitchen.summary;
    final chips = _kitchen.showMealChips
        ? [
            MealChips(
              sessions: _kitchen.sessions,
              selectedId: summary?.session.id,
              onSelected: _kitchen.select,
            ),
            const SizedBox(height: 8),
          ]
        : const <Widget>[];
    if (summary == null) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          ...chips,
          const Expanded(
            child: Center(
              child: Text(
                'אין ארוחה פתוחה כרגע',
                style: TextStyle(fontSize: 26, color: Color(0xFF555555)),
              ),
            ),
          ),
        ],
      );
    }
    final closed = !summary.session.isOpen;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        ...chips,
        Text(
          '${summary.session.mealType.labelHe} · '
          '${summary.choseCount} מתוך ${summary.childCount} בחרו'
          '${closed ? ' · נסגרה (לקריאה בלבד)' : ''}',
          style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w700),
        ),
        const SizedBox(height: 10),
        Expanded(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Expanded(flex: 5, child: TotalsPanel(totals: summary.totals)),
              const SizedBox(width: 16),
              Expanded(
                flex: 7,
                child: ChildSummaryList(
                  choices: summary.choices,
                  pending: summary.pending,
                  showAmounts: closed,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}
