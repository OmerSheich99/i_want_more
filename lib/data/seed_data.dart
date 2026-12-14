import 'package:flutter/material.dart';

import '../models/child.dart';
import '../models/handwash_step.dart';

/// Fixed seed data for Sprint 01. Names are fictional (PRD F1, NFR-1.9).
/// Management screens for children (FR-04) come in a later sprint.
class SeedData {
  SeedData._();

  /// Fixed order: this is also the order of the cards on the meal screen.
  static const List<Child> children = [
    Child(id: 'c1', name: 'דני'),
    Child(id: 'c2', name: 'נועה'),
    Child(id: 'c3', name: 'יואב'),
    Child(id: 'c4', name: 'מאיה'),
    Child(id: 'c5', name: 'איתי'),
    Child(id: 'c6', name: 'שירה'),
  ];

  /// The 5 fixed handwashing steps (FR-1.6).
  static const List<HandwashStep> handwashSteps = [
    HandwashStep(order: 1, text: 'פותחים את הברז', icon: Icons.water_drop),
    HandwashStep(order: 2, text: 'סבון על הידיים', icon: Icons.soap),
    HandwashStep(order: 3, text: 'משפשפים', icon: Icons.back_hand),
    HandwashStep(order: 4, text: 'שוטפים במים', icon: Icons.wash),
    HandwashStep(order: 5, text: 'מנגבים במגבת', icon: Icons.dry),
  ];
}
