import 'package:flutter/material.dart';

import '../../../core/app_theme.dart';

/// One option of a group, for staff screens (PRD F5, FR-5.3, FR-5.7). The
/// selected one also has a ✓ and bold text, so colour is not the only sign
/// (NFR-5.7).
class SelectButton extends StatelessWidget {
  const SelectButton({
    super.key,
    required this.label,
    required this.selected,
    required this.onPressed,
    this.width,
    this.textDirection,
  });

  final String label;
  final bool selected;
  final VoidCallback onPressed;

  /// Fixed width; the text shrinks if it does not fit. By default the button
  /// is as wide as its text.
  final double? width;
  final TextDirection? textDirection;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    const height = AppTheme.minStaffButton;
    return Semantics(
      selected: selected,
      child: OutlinedButton(
        onPressed: onPressed,
        style: OutlinedButton.styleFrom(
          minimumSize: Size(width ?? height, height),
          maximumSize: Size(width ?? double.infinity, height),
          padding: EdgeInsets.symmetric(horizontal: width == null ? 14 : 6),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(10),
          ),
          backgroundColor: selected ? scheme.primaryContainer : Colors.white,
          foregroundColor: selected
              ? scheme.onPrimaryContainer
              : scheme.onSurface,
          side: selected
              ? BorderSide(color: scheme.primary, width: 2)
              : BorderSide(color: scheme.outline),
          textStyle: TextStyle(
            fontSize: 16,
            fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
          ),
        ),
        child: FittedBox(
          fit: BoxFit.scaleDown,
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (selected) ...[
                const Icon(Icons.check, size: 18),
                const SizedBox(width: 4),
              ],
              Text(label, textDirection: textDirection),
            ],
          ),
        ),
      ),
    );
  }
}
