import 'dart:math' as math;
import 'package:flutter/painting.dart';

/// Single canonical projection mapping normalized optical bench grid coordinates
/// (0..cols-1, 0..rows-1) onto any screen size or aspect ratio.
/// Shared identically by static painter, dynamic painter, and touch hit-testing.
class BenchViewport {
  BenchViewport.forBench({
    required this.size,
    required this.cols,
    required this.rows,
    required bool minimalChrome,
  }) {
    final padding = minimalChrome
        ? const EdgeInsets.symmetric(horizontal: 10, vertical: 10)
        : const EdgeInsets.symmetric(horizontal: 15, vertical: 14);
    final availW = math.max(1.0, size.width - padding.horizontal);
    final availH = math.max(1.0, size.height - padding.vertical);
    cellSize = math.min(availW / cols, availH / rows);
    final boardW = cellSize * cols;
    final boardH = cellSize * rows;
    originX = padding.left + (availW - boardW) * 0.5;
    originY = padding.top + (availH - boardH) * 0.5;
    boardRect = Rect.fromLTWH(originX, originY, boardW, boardH);
  }

  final Size size;
  final int cols;
  final int rows;
  late final double cellSize;
  late final double originX;
  late final double originY;
  late final Rect boardRect;

  double get orbitalRingRadius => (cellSize * 0.74).clamp(32.0, 48.0);

  Offset gridToScreen(double gx, double gy) {
    return Offset(
      originX + (gx + 0.5) * cellSize,
      originY + (gy + 0.5) * cellSize,
    );
  }

  Offset screenToGrid(Offset pos) {
    return Offset(
      (pos.dx - originX) / cellSize - 0.5,
      (pos.dy - originY) / cellSize - 0.5,
    );
  }
}
