import 'package:flutter/material.dart';

import '../../../models/child.dart';
import '../../../models/meal_type.dart';

/// Asks staff to confirm closing the meal and names the children who did
/// not choose yet (PRD F3, FR-3.7) and those still in an extra round (PRD F4,
/// FR-4.14). Returns true only for "close meal".
Future<bool> confirmCloseMeal(
  BuildContext context, {
  required MealType mealType,
  required List<Child> pending,
  required List<Child> inExtraRound,
}) async {
  final ok = await showDialog<bool>(
    context: context,
    builder: (context) => AlertDialog(
      title: Text('לסגור את ארוחת ה${mealType.labelHe}?'),
      content: Text(
        [
          if (pending.isNotEmpty)
            '${pending.length == 1 ? 'ילד אחד עוד לא בחר' : '${pending.length} ילדים עוד לא בחרו'}: '
                '${pending.map((c) => c.name).join(', ')}.',
          if (inExtraRound.isNotEmpty)
            'עדיין בסבב נוסף: ${inExtraRound.map((c) => c.name).join(', ')}.',
          'הבחירות נשמרות בהיסטוריה.',
        ].join('\n'),
        style: const TextStyle(fontSize: 18),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context, false),
          child: const Text('ביטול'),
        ),
        FilledButton(
          onPressed: () => Navigator.pop(context, true),
          child: const Text('סגור ארוחה'),
        ),
      ],
    ),
  );
  return ok ?? false;
}
