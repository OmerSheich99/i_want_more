import 'package:flutter/material.dart';

/// Reminds staff that some food of [childName] is not documented yet, before
/// the "after" handwashing (PRD F5, FR-5.5). True: document now; false: go on
/// without; null: the dialog was dismissed.
Future<bool?> remindToDocument(BuildContext context, String childName) =>
    showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text('עוד לא תועד כמה נאכל · $childName'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            style: TextButton.styleFrom(minimumSize: const Size(48, 48)),
            child: const Text('להמשיך בלי תיעוד'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('לתעד עכשיו'),
          ),
        ],
      ),
    );
