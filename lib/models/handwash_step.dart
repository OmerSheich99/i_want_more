import 'package:flutter/widgets.dart';

/// Which of the two handwashing sequences is running (PRD F1, FR-1.8).
enum HandwashPhase { before, after }

/// One fixed step of the handwashing sequence (PRD F1, FR-1.6).
class HandwashStep {
  const HandwashStep({
    required this.order,
    required this.text,
    required this.icon,
  });

  /// 1-based position in the sequence.
  final int order;

  /// Short Hebrew text, shown and read aloud.
  final String text;

  /// Placeholder picture until real photos are added.
  final IconData icon;
}
