import 'package:flutter/material.dart';

import '../../core/widgets/coming_soon_body.dart';

/// Kitchen dashboard (PRD v1.0 S07). Implemented in F3.
class KitchenDashboardScreen extends StatelessWidget {
  const KitchenDashboardScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('דשבורד מטבח')),
      body: const ComingSoonBody(featureId: 'F3'),
    );
  }
}
