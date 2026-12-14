/// One food on a child's safe board, at a fixed position (PRD F2, FR-2.1).
///
/// [row] and [col] are 0-based in a 3x3 grid. Column 0 is the start of the
/// reading direction, i.e. the right-hand side in the Hebrew (RTL) layout.
class BoardItem {
  const BoardItem({
    required this.childId,
    required this.foodId,
    required this.row,
    required this.col,
  });

  static const int size = 3;

  final String childId;
  final String foodId;
  final int row;
  final int col;

  /// Position in a row-major list of [size] x [size] slots.
  int get slotIndex => row * size + col;
}
