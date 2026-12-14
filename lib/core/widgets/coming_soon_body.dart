import 'package:flutter/material.dart';

/// Temporary body for a screen whose feature is not implemented yet.
/// Each feature replaces it with its real UI.
class ComingSoonBody extends StatelessWidget {
  const ComingSoonBody({super.key, required this.featureId});

  final String featureId;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Text(
        'בבנייה ($featureId)',
        style: Theme.of(context).textTheme.headlineSmall,
      ),
    );
  }
}
