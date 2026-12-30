import 'package:flutter/material.dart';

import '../../../models/meal_type.dart';

/// The meal has no menu for today, so it cannot be opened (PRD F6, FR-6.5).
/// True: set the menu now.
Future<bool> askToSetMenu(BuildContext context, MealType type) async =>
    await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text('עוד לא הוגדר תפריט ל${type.labelHe} היום'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            style: TextButton.styleFrom(minimumSize: const Size(48, 48)),
            child: const Text('ביטול'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('להגדיר עכשיו'),
          ),
        ],
      ),
    ) ??
    false;
