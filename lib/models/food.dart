import 'package:flutter/widgets.dart';

/// A food that can appear on a child's choice board (PRD F2, section 11).
///
/// Seed data only in Sprint 01, so it is not serialized. [icon] is a
/// placeholder until free-licence photos are added (FR-2.3).
class Food {
  const Food({required this.id, required this.nameHe, required this.icon});

  final String id;
  final String nameHe;
  final IconData icon;
}
