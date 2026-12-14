import 'package:flutter/material.dart';

import '../../../models/food.dart';

/// One slot of the 3x3 board: a food (picture + name) or an empty slot
/// (PRD F2, FR-2.2, FR-2.3, FR-2.12, NFR-2.5).
class FoodTile extends StatelessWidget {
  const FoodTile({
    super.key,
    required this.food,
    required this.selected,
    required this.onTap,
  });

  final Food food;

  /// The food is on the plate: calm highlight (FR-2.12).
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return LayoutBuilder(
      builder: (context, box) {
        final side = box.biggest.shortestSide;
        return Semantics(
          label: food.nameHe,
          button: true,
          excludeSemantics: true,
          child: Material(
            color: selected ? scheme.primaryContainer : Colors.white,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(20),
              side: BorderSide(
                color: selected ? scheme.primary : scheme.outlineVariant,
                width: selected ? 2.5 : 1,
              ),
            ),
            child: InkWell(
              borderRadius: BorderRadius.circular(20),
              onTap: onTap,
              child: Padding(
                padding: EdgeInsets.all(side * 0.06),
                child: Column(
                  children: [
                    // Placeholder picture until real photos are added.
                    Expanded(
                      child: FittedBox(
                        child: Icon(food.icon, color: scheme.primary),
                      ),
                    ),
                    SizedBox(height: side * 0.03),
                    FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text(
                        food.nameHe,
                        style: TextStyle(
                          fontSize: side * 0.15,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}

/// A slot whose food is not shown today. It stays empty in its place, does
/// nothing when tapped and makes no sound (FR-2.2, AC-2.7, NFR-2.3).
class EmptySlot extends StatelessWidget {
  const EmptySlot({super.key});

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: 'משבצת ריקה',
      child: CustomPaint(
        painter: _DashedBorderPainter(color: const Color(0xFFCFCFCF)),
        child: const SizedBox.expand(),
      ),
    );
  }
}

class _DashedBorderPainter extends CustomPainter {
  _DashedBorderPainter({required this.color});

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final rrect = RRect.fromRectAndRadius(
      Offset.zero & size,
      const Radius.circular(20),
    ).deflate(1);
    canvas.drawRRect(rrect, Paint()..color = const Color(0xFFFAFAFA));
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.5;
    for (final metric in (Path()..addRRect(rrect)).computeMetrics()) {
      for (double d = 0; d < metric.length; d += 14) {
        canvas.drawPath(metric.extractPath(d, d + 7), paint);
      }
    }
  }

  @override
  bool shouldRepaint(_DashedBorderPainter old) => old.color != color;
}
