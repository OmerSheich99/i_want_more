import 'package:flutter/material.dart';

import '../../../models/handwash_step.dart';

/// Fixed transition strip "שטיפה ← אוכל ← שטיפה" (PRD F1, FR-1.8).
/// In RTL the first stage is on the right. The current stage is highlighted.
class TransitionStrip extends StatelessWidget {
  const TransitionStrip({super.key, required this.phase});

  final HandwashPhase phase;

  @override
  Widget build(BuildContext context) {
    final active = phase == HandwashPhase.before ? 0 : 2;
    const labels = ['שטיפה', 'אוכל', 'שטיפה'];
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        for (var i = 0; i < labels.length; i++) ...[
          if (i > 0)
            const Padding(
              padding: EdgeInsets.symmetric(horizontal: 8),
              child: Text(
                '←',
                style: TextStyle(fontSize: 20, color: Color(0xFF777777)),
              ),
            ),
          _Stage(label: labels[i], active: i == active),
        ],
      ],
    );
  }
}

class _Stage extends StatelessWidget {
  const _Stage({required this.label, required this.active});

  final String label;
  final bool active;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Container(
      key: active ? const ValueKey('activeStage') : null,
      padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 6),
      decoration: BoxDecoration(
        color: active ? scheme.primaryContainer : Colors.transparent,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: active ? scheme.primary : const Color(0xFFBBBBBB),
        ),
      ),
      child: Text(
        label,
        style: TextStyle(
          fontSize: 18,
          fontWeight: active ? FontWeight.w700 : FontWeight.w400,
          color: active ? scheme.onPrimaryContainer : const Color(0xFF777777),
        ),
      ),
    );
  }
}
