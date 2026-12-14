import 'package:flutter/material.dart';

import '../../core/app_routes.dart';
import '../../core/widgets/big_nav_button.dart';

/// Staff home (PRD v1.0 screen S02): entry point to the meal flow and the kitchen.
class HomeScreen extends StatelessWidget {
  const HomeScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('אני רוצה עוד')),
      body: Center(
        child: Wrap(
          spacing: 32,
          runSpacing: 32,
          alignment: WrapAlignment.center,
          children: [
            BigNavButton(
              icon: Icons.restaurant,
              label: 'ארוחה',
              onTap: () => Navigator.pushNamed(context, AppRoutes.mealStart),
            ),
            BigNavButton(
              icon: Icons.soup_kitchen,
              label: 'מטבח',
              onTap: () => Navigator.pushNamed(context, AppRoutes.kitchen),
            ),
          ],
        ),
      ),
    );
  }
}
