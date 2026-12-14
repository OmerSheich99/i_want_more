import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';

import '../../../core/app_theme.dart';

/// What staff chose in the exit dialog (PRD F1, FR-1.13).
enum StaffExitAction { resume, backToList, skip }

/// Small, quiet staff button in child mode. Opens only after a 2-second press,
/// so a child does not leave by accident. It is NOT a security mechanism
/// (PRD F1, NFR-1.10).
class StaffExitButton extends StatelessWidget {
  const StaffExitButton({
    super.key,
    required this.onAction,
    this.showSkip = true,
  });

  static const Duration holdDuration = Duration(seconds: 2);

  final ValueChanged<StaffExitAction> onAction;

  /// "Skip" belongs to handwashing; the choice board hides it (PRD F2, FR-2.9).
  final bool showSkip;

  Future<void> _openDialog(BuildContext context) async {
    final action = await showDialog<StaffExitAction>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('אפשרויות צוות'),
        actions: [
          if (showSkip)
            TextButton(
              onPressed: () => Navigator.pop(context, StaffExitAction.skip),
              child: const Text('דלג על השטיפה'),
            ),
          TextButton(
            onPressed: () => Navigator.pop(context, StaffExitAction.backToList),
            child: const Text('חזרה לרשימה'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, StaffExitAction.resume),
            child: const Text('המשך'),
          ),
        ],
      ),
    );
    onAction(action ?? StaffExitAction.resume);
  }

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: 'כפתור צוות, לחיצה ארוכה',
      button: true,
      child: RawGestureDetector(
        gestures: {
          LongPressGestureRecognizer:
              GestureRecognizerFactoryWithHandlers<LongPressGestureRecognizer>(
                () => LongPressGestureRecognizer(duration: holdDuration),
                (r) => r.onLongPress = () => _openDialog(context),
              ),
        },
        child: Container(
          key: const ValueKey('staffExitButton'),
          width: AppTheme.minStaffButton,
          height: AppTheme.minStaffButton,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            border: Border.all(color: const Color(0xFFCCCCCC)),
          ),
          child: const Icon(
            Icons.more_horiz,
            size: 20,
            color: Color(0xFFAAAAAA),
          ),
        ),
      ),
    );
  }
}
