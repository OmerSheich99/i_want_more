import 'package:flutter/material.dart';

import '../../core/widgets/coming_soon_body.dart';

/// Meal selection and children grid (PRD v1.0 S02/S03). Implemented in F1.
class MealStartScreen extends StatelessWidget {
  const MealStartScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('ארוחה')),
      body: const ComingSoonBody(featureId: 'F1'),
    );
  }
}
