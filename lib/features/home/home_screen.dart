import 'package:flutter/material.dart';

import '../../core/app_routes.dart';
import '../../core/widgets/big_nav_button.dart';

/// Staff home (PRD v1.0 screen S02): entry point to the meal flow, the kitchen
/// and today's menu (PRD F6, FR-6.1).
class HomeScreen extends StatelessWidget {
  const HomeScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('אני רוצה עוד')),
      body: Center(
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
                onTap: () => Navigator.pushNamed(context, AppRoutes.mealType),
              ),
              BigNavButton(
                icon: Icons.soup_kitchen,
                label: 'מטבח',
                onTap: () => Navigator.pushNamed(context, AppRoutes.kitchen),
              ),
              BigNavButton(
                icon: Icons.menu_book,
                label: 'תפריט היום',
                onTap: () => Navigator.pushNamed(context, AppRoutes.dailyMenu),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
