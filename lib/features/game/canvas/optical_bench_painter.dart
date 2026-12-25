import 'dart:math' as math;
import 'package:flutter/material.dart';
import '../../../app/theme.dart';
import '../../../core/optics/optical_models.dart';
import '../../../core/optics/spectral_color.dart';
import '../bench_controller.dart';
import 'bench_viewport.dart';

/// Static optical bench plate, vignette, precision etched grid, crosshairs,
/// brass calibration ticks, and corner L-brackets.
/// Hosted in its own RepaintBoundary so 120Hz animations incur ZERO static redraws.
class StaticOpticalBenchPainter extends CustomPainter {
  const StaticOpticalBenchPainter({
    required this.cols,
    required this.rows,
    required this.minimalChrome,
  });

  final int cols;
  final int rows;
  final bool minimalChrome;

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) return;
    final vp = BenchViewport.forBench(
      size: size,
      cols: cols,
      rows: rows,
      minimalChrome: minimalChrome,
    );

    final fullRect = Offset.zero & size;
    final bgPaint = Paint()
      ..shader = const RadialGradient(
        center: Alignment.center,
        radius: 0.78,
        colors: [
          Color(0xFF0E172B),
          Color(0xFF090E1B),
          LumenColors.obsidian,
        ],
        stops: [0.0, 0.50, 0.90],
      ).createShader(fullRect);
    canvas.drawRect(fullRect, bgPaint);

    // Optical obsidian glass bench plate
    final plateRect = vp.boardRect.inflate(7);
    final plateRRect = RRect.fromRectAndRadius(
      plateRect,
      const Radius.circular(18),
    );
    canvas.drawRRect(
      plateRRect,
      Paint()..color = const Color(0xFF070B14).withValues(alpha: 0.78),
    );
    canvas.drawRRect(
      plateRRect,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.0
        ..color = LumenColors.benchTick.withValues(alpha: 0.70),
    );

    // Subtle brass corner calibration L-brackets (Carl Zeiss optical bench signature)
    final cornerPaint = Paint()
      ..color = LumenColors.brass.withValues(alpha: 0.52)
      ..strokeWidth = 1.4
      ..strokeCap = StrokeCap.round
      ..style = PaintingStyle.stroke;
    const cl = 11.0;
    final r = plateRect.deflate(2);
    final corners = Path()
      // Top-left
      ..moveTo(r.left, r.top + cl)
      ..lineTo(r.left, r.top + 4)
      ..moveTo(r.left + 4, r.top)
      ..lineTo(r.left + cl, r.top)
      // Top-right
      ..moveTo(r.right - cl, r.top)
      ..lineTo(r.right - 4, r.top)
      ..moveTo(r.right, r.top + 4)
      ..lineTo(r.right, r.top + cl)
      // Bottom-left
      ..moveTo(r.left, r.bottom - cl)
      ..lineTo(r.left, r.bottom - 4)
      ..moveTo(r.left + 4, r.bottom)
      ..lineTo(r.left + cl, r.bottom)
      // Bottom-right
      ..moveTo(r.right - cl, r.bottom)
      ..lineTo(r.right - 4, r.bottom)
      ..moveTo(r.right, r.bottom - 4)
      ..lineTo(r.right, r.bottom - cl);
    canvas.drawPath(corners, cornerPaint);

    // Etched hairline drafting grid
    final gridPaint = Paint()
      ..color = LumenColors.benchGrid.withValues(alpha: 0.45)
      ..strokeWidth = 0.85;
    final rect = vp.boardRect;
    for (var c = 0; c <= vp.cols; c++) {
      final x = rect.left + c * vp.cellSize;
      canvas.drawLine(Offset(x, rect.top), Offset(x, rect.bottom), gridPaint);
    }
    for (var rIdx = 0; rIdx <= vp.rows; rIdx++) {
      final y = rect.top + rIdx * vp.cellSize;
      canvas.drawLine(Offset(rect.left, y), Offset(rect.right, y), gridPaint);
    }

    // Calibration crosshairs (+) batched into one Path
    final crossPath = Path();
    const arm = 2.6;
    for (var c = 0; c < vp.cols; c++) {
      for (var rIdx = 0; rIdx < vp.rows; rIdx++) {
        final center = vp.gridToScreen(c.toDouble(), rIdx.toDouble());
        crossPath
          ..moveTo(center.dx - arm, center.dy)
          ..lineTo(center.dx + arm, center.dy)
          ..moveTo(center.dx, center.dy - arm)
          ..lineTo(center.dx, center.dy + arm);
      }
    }
    canvas.drawPath(
      crossPath,
      Paint()
        ..color = LumenColors.benchTick.withValues(alpha: 0.58)
        ..strokeWidth = 0.9
        ..strokeCap = StrokeCap.round
        ..style = PaintingStyle.stroke,
    );

    if (!minimalChrome) {
      final tickPath = Path();
      for (var c = 0; c < vp.cols; c++) {
        final x = rect.left + (c + 0.5) * vp.cellSize;
        tickPath
          ..moveTo(x, rect.top - 6)
          ..lineTo(x, rect.top - 1.5)
          ..moveTo(x, rect.bottom + 1.5)
          ..lineTo(x, rect.bottom + 6);
      }
      for (var rIdx = 0; rIdx < vp.rows; rIdx++) {
        final y = rect.top + (rIdx + 0.5) * vp.cellSize;
        tickPath
          ..moveTo(rect.left - 6, y)
          ..lineTo(rect.left - 1.5, y)
          ..moveTo(rect.right + 1.5, y)
          ..lineTo(rect.right + 6, y);
      }
      canvas.drawPath(
        tickPath,
        Paint()
          ..color = LumenColors.brass.withValues(alpha: 0.36)
          ..strokeWidth = 1.0
          ..style = PaintingStyle.stroke,
      );
    }
  }

  @override
  bool shouldRepaint(covariant StaticOpticalBenchPainter oldDelegate) {
    return oldDelegate.cols != cols ||
        oldDelegate.rows != rows ||
        oldDelegate.minimalChrome != minimalChrome;
  }
}

/// Dynamic 120Hz optical rays, dust motes, caustic blooms, instruments,
/// ghost hints, and collision-aware Orbital Protractor Ring.
/// Pre-allocates reusable Paints/Paths and caches laid-out degree TextPainters
/// to maintain zero per-frame allocation jank.
class OpticalBenchPainter extends CustomPainter {
  OpticalBenchPainter({
    required this.controller,
    required this.pulse,
    required this.showGlyphs,
    required this.reducedMotion,
    this.minimalChrome = false,
    super.repaint,
  });

  final BenchController controller;
  final Animation<double> pulse;
  final bool showGlyphs;
  final bool reducedMotion;
  final bool minimalChrome;

  // Static cache of laid-out degree label TextPainters (at most 16 discrete angles).
  static final Map<String, TextPainter> _degreeCache = {};

  static TextPainter _degreePainter(String degText) {
    return _degreeCache.putIfAbsent(degText, () {
      return TextPainter(
        text: TextSpan(
          text: degText,
          style: const TextStyle(
            fontFamily: 'LumenMono',
            fontSize: 11,
            fontWeight: FontWeight.w700,
            color: LumenColors.inkPrimary,
            letterSpacing: 0.6,
          ),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
    });
  }

  // Reusable Paints & Paths to eliminate inner-loop GC churn at 120Hz.
  final Paint _fillPaint = Paint()..style = PaintingStyle.fill;
  final Paint _strokePaint = Paint()
    ..style = PaintingStyle.stroke
    ..strokeCap = StrokeCap.round
    ..strokeJoin = StrokeJoin.round;
  final Paint _wideGlowPaint = Paint()
    ..style = PaintingStyle.stroke
    ..strokeCap = StrokeCap.round
    ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 9.0);
  final Paint _medGlowPaint = Paint()
    ..style = PaintingStyle.stroke
    ..strokeCap = StrokeCap.round
    ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 3.0);
  final Paint _softBlurFill = Paint()
    ..style = PaintingStyle.fill
    ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 5.5);
  final Paint _wideCrystalBlur = Paint()
    ..style = PaintingStyle.fill
    ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 12.0);
  final Path _scratchPath = Path();
  final Map<SpectralColor, Path> _rayPathsByColor = {
    for (final c in SpectralColor.values) c: Path(),
  };

  static final List<(double, double, double, double)> _motes = List.generate(24, (i) {
    final a = (i * 1.6180339887) % 1.0;
    final b = ((i * 0.7548776662) + 0.13) % 1.0;
    final r = 0.8 + (i % 4) * 0.45;
    final speed = 0.4 + (i % 5) * 0.15;
    return (a, b, r, speed);
  });

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) return;
    final t = reducedMotion ? 0.25 : pulse.value;
    final vp = BenchViewport.forBench(
      size: size,
      cols: controller.cols,
      rows: controller.rows,
      minimalChrome: minimalChrome,
    );

    // Pre-transform ray endpoints once per frame for dust motes & batched rendering.
    final segments = controller.trace.segments;
    final screenSegs = List<(Offset, Offset, RaySegment)>.generate(
      segments.length,
      (i) {
        final s = segments[i];
        return (vp.gridToScreen(s.x1, s.y1), vp.gridToScreen(s.x2, s.y2), s);
      },
      growable: false,
    );

    _paintDustMotes(canvas, vp, screenSegs, t);
    _paintGhostHint(canvas, vp, t);
    _paintBatchedRays(canvas, vp, screenSegs, t);
    _paintSparks(canvas, vp, t);
    _paintPieces(canvas, vp, t);
    _paintOrbitalProtractor(canvas, vp);
  }

  void _paintDustMotes(
    Canvas canvas,
    BenchViewport vp,
    List<(Offset, Offset, RaySegment)> screenSegs,
    double t,
  ) {
    final rect = vp.boardRect;
    final thresh = vp.cellSize * 0.55;
    final threshSq = thresh * thresh;

    for (var i = 0; i < _motes.length; i++) {
      final (bx, by, radius, speed) = _motes[i];
      final driftX = reducedMotion
          ? 0.0
          : math.sin((t * 2 * math.pi * speed) + i) * 6.5;
      final driftY = reducedMotion
          ? 0.0
          : math.cos((t * 2 * math.pi * speed * 0.7) + i * 2) * 6.5;
      final px = rect.left + bx * rect.width + driftX;
      final py = rect.top + by * rect.height + driftY;

      var glowColor = LumenColors.inkSecondary;
      var alpha = 0.13;
      for (var sIdx = 0; sIdx < screenSegs.length; sIdx++) {
        final (a, b, seg) = screenSegs[sIdx];
        final dSq = _distSqToSegment(px, py, a.dx, a.dy, b.dx, b.dy);
        if (dSq < threshSq) {
          glowColor = seg.color.color;
          final ratio = 1.0 - (dSq / threshSq);
          alpha = (0.62 * ratio).clamp(0.18, 0.70);
          break;
        }
      }
      _fillPaint
        ..shader = null
        ..color = glowColor.withValues(alpha: alpha);
      canvas.drawCircle(Offset(px, py), radius, _fillPaint);
    }
  }

  void _paintGhostHint(Canvas canvas, BenchViewport vp, double t) {
    final hint = controller.activeHint;
    if (hint == null) return;
    final piece = controller.pieces.where((p) => p.id == hint.id).firstOrNull;
    if (piece == null) return;

    final center = vp.gridToScreen(hint.x, hint.y);
    final pulseAlpha = 0.48 + 0.32 * math.sin(t * 2 * math.pi * 2.0);
    _strokePaint
      ..shader = null
      ..color = LumenColors.cyan.withValues(alpha: pulseAlpha)
      ..strokeWidth = 1.8;

    canvas.drawCircle(center, vp.cellSize * 0.44, _strokePaint);
    canvas.save();
    canvas.translate(center.dx, center.dy);
    canvas.rotate(hint.angleDeg * math.pi / 180.0);
    if (piece.type == OpticType.mirror || piece.type == OpticType.splitter) {
      final halfLen = vp.cellSize * 0.40;
      _strokePaint
        ..color = LumenColors.cyan.withValues(alpha: (pulseAlpha + 0.15).clamp(0.0, 1.0))
        ..strokeWidth = 3.2;
      canvas.drawLine(Offset(-halfLen, 0), Offset(halfLen, 0), _strokePaint);
    } else if (piece.type == OpticType.prism) {
      _buildPrismPath(_scratchPath, vp.cellSize * 0.34);
      canvas.drawPath(_scratchPath, _strokePaint);
    }
    canvas.restore();
  }

  /// Batches all ray segments by SpectralColor into at most 7 Path objects so
  /// expensive GPU MaskFilter blurs execute once per active color, not per segment!
  void _paintBatchedRays(
    Canvas canvas,
    BenchViewport vp,
    List<(Offset, Offset, RaySegment)> screenSegs,
    double t,
  ) {
    if (screenSegs.isEmpty) return;

    for (final p in _rayPathsByColor.values) {
      p.reset();
    }
    final activeColors = <SpectralColor>{};
    for (var i = 0; i < screenSegs.length; i++) {
      final (p1, p2, seg) = screenSegs[i];
      _rayPathsByColor[seg.color]!
        ..moveTo(p1.dx, p1.dy)
        ..lineTo(p2.dx, p2.dy);
      activeColors.add(seg.color);
    }

    final wideWidth = (vp.cellSize * 0.34).clamp(11.0, 19.0);
    final medWidth = (vp.cellSize * 0.14).clamp(5.0, 8.5);

    for (final color in activeColors) {
      final path = _rayPathsByColor[color]!;
      final col = color.color;

      // Pass 1: Wide atmospheric bloom (1 GPU blur call per active color!)
      _wideGlowPaint
        ..color = col.withValues(alpha: 0.21)
        ..strokeWidth = wideWidth;
      canvas.drawPath(path, _wideGlowPaint);

      // Pass 2: Medium spectral glow
      _medGlowPaint
        ..color = col.withValues(alpha: 0.54)
        ..strokeWidth = medWidth;
      canvas.drawPath(path, _medGlowPaint);

      // Pass 3: Crisp saturated beam body
      _strokePaint
        ..shader = null
        ..color = col.withValues(alpha: 0.96)
        ..strokeWidth = 2.9;
      canvas.drawPath(path, _strokePaint);

      // Pass 4: Pure incandescent white core filament
      _strokePaint
        ..color = Colors.white.withValues(alpha: 0.90)
        ..strokeWidth = 1.2;
      canvas.drawPath(path, _strokePaint);
    }

    // Subtle photon beads + optional colorblind glyphs
    final minPhotonDistSq = (vp.cellSize * 0.65) * (vp.cellSize * 0.65);
    final minGlyphDistSq = (vp.cellSize * 0.9) * (vp.cellSize * 0.9);
    for (var i = 0; i < screenSegs.length; i++) {
      final (p1, p2, seg) = screenSegs[i];
      final dx = p2.dx - p1.dx;
      final dy = p2.dy - p1.dy;
      final distSq = dx * dx + dy * dy;

      if (!reducedMotion && distSq > minPhotonDistSq) {
        final phase = (t * 2.0 + seg.depth * 0.19) % 1.0;
        final px = p1.dx + dx * phase;
        final py = p1.dy + dy * phase;
        _fillPaint
          ..shader = null
          ..color = Colors.white.withValues(alpha: 0.88);
        canvas.drawCircle(Offset(px, py), 2.3, _fillPaint);
      }

      if (showGlyphs && seg.color != SpectralColor.white && distSq > minGlyphDistSq) {
        final mid = Offset(p1.dx + dx * 0.5, p1.dy + dy * 0.5);
        _drawSpectralGlyph(canvas, mid, seg.color, 4.6);
      }
    }
  }

  void _paintSparks(Canvas canvas, BenchViewport vp, double t) {
    final breathe = reducedMotion ? 1.0 : (0.88 + 0.15 * math.sin(t * 2 * math.pi * 3));
    for (final s in controller.trace.sparks) {
      final pos = vp.gridToScreen(s.x, s.y);
      final baseR = switch (s.kind) {
        SparkKind.absorb => 5.5,
        SparkKind.reflection => 7.0,
        SparkKind.split => 8.5,
        SparkKind.refraction => 9.5,
        SparkKind.crystalHit => 11.0,
      };
      _softBlurFill.color = s.color.color.withValues(alpha: 0.42);
      canvas.drawCircle(pos, baseR * breathe, _softBlurFill);
      _fillPaint
        ..shader = null
        ..color = Colors.white.withValues(alpha: 0.92);
      canvas.drawCircle(pos, 2.3, _fillPaint);
    }
  }

  void _paintPieces(Canvas canvas, BenchViewport vp, double t) {
    final selectedId = controller.selectedId;
    final refractedIds = <String>{};
    for (final s in controller.trace.sparks) {
      if (s.kind == SparkKind.refraction) {
        for (final p in controller.pieces) {
          if (p.type == OpticType.prism &&
              (p.x - s.x).abs() < 0.2 &&
              (p.y - s.y).abs() < 0.2) {
            refractedIds.add(p.id);
          }
        }
      }
    }

    for (final p in controller.pieces) {
      final center = vp.gridToScreen(p.x, p.y);
      final isSelected = p.id == selectedId;
      switch (p.type) {
        case OpticType.emitter:
          _drawEmitter(canvas, center, p, vp.cellSize, isSelected, t);
          break;
        case OpticType.mirror:
          _drawMirror(canvas, center, p, vp.cellSize, isSelected);
          break;
        case OpticType.splitter:
          _drawSplitter(canvas, center, p, vp.cellSize, isSelected);
          break;
        case OpticType.prism:
          _drawPrism(canvas, center, p, vp.cellSize, isSelected, refractedIds.contains(p.id));
          break;
        case OpticType.filter:
          _drawFilter(canvas, center, p, vp.cellSize, isSelected);
          break;
        case OpticType.crystal:
          _drawCrystal(canvas, center, p, vp.cellSize, isSelected, t);
          break;
        case OpticType.occluder:
          _drawOccluder(canvas, center, vp.cellSize);
          break;
      }
    }
  }

  void _drawEmitter(
    Canvas canvas,
    Offset center,
    OpticPiece piece,
    double cell,
    bool isSelected,
    double t,
  ) {
    final r = cell * 0.34;
    canvas.save();
    canvas.translate(center.dx, center.dy);
    canvas.rotate(piece.normalizedAngle * math.pi / 180.0);

    _softBlurFill.color = piece.color.color.withValues(alpha: 0.24);
    canvas.drawCircle(Offset.zero, r * 1.4, _softBlurFill);

    final bodyRect = Rect.fromCenter(
      center: Offset.zero,
      width: r * 1.95,
      height: r * 1.65,
    );
    final body = RRect.fromRectAndRadius(bodyRect, Radius.circular(r * 0.45));
    _fillPaint.shader = const LinearGradient(
      begin: Alignment.topLeft,
      end: Alignment.bottomRight,
      colors: [LumenColors.brassHighlight, LumenColors.brass, LumenColors.brassShadow],
    ).createShader(bodyRect);
    canvas.drawRRect(body, _fillPaint);
    _fillPaint.shader = null;

    _fillPaint.color = LumenColors.obsidian;
    canvas.drawCircle(Offset.zero, r * 0.56, _fillPaint);

    final nozzle = Rect.fromLTWH(r * 0.52, -r * 0.34, r * 0.58, r * 0.68);
    _fillPaint.color = LumenColors.brassHighlight;
    canvas.drawRRect(
      RRect.fromRectAndRadius(nozzle, Radius.circular(r * 0.14)),
      _fillPaint,
    );

    final pulseR = r * (0.34 + (reducedMotion ? 0.0 : 0.04 * math.sin(t * 2 * math.pi * 2)));
    _fillPaint.color = piece.color.color;
    canvas.drawCircle(Offset.zero, pulseR, _fillPaint);
    _fillPaint.color = Colors.white;
    canvas.drawCircle(Offset.zero, pulseR * 0.55, _fillPaint);

    if (isSelected) {
      _strokePaint
        ..shader = null
        ..color = LumenColors.cyan.withValues(alpha: 0.85)
        ..strokeWidth = 1.6;
      canvas.drawCircle(Offset.zero, r * 1.28, _strokePaint);
    }
    canvas.restore();

    if (showGlyphs && piece.color != SpectralColor.white) {
      _drawSpectralGlyph(canvas, center + Offset(-r * 0.9, -r * 0.9), piece.color, 4.4);
    }
  }

  void _drawMirror(
    Canvas canvas,
    Offset center,
    OpticPiece piece,
    double cell,
    bool isSelected,
  ) {
    final halfLen = cell * 0.42;
    canvas.save();
    canvas.translate(center.dx, center.dy);
    canvas.rotate(piece.normalizedAngle * math.pi / 180.0);

    if (piece.movable) {
      _strokePaint
        ..shader = null
        ..color = LumenColors.brass.withValues(alpha: isSelected ? 0.72 : 0.30)
        ..strokeWidth = 1.0;
      canvas.drawCircle(Offset.zero, cell * 0.36, _strokePaint);
    }

    if (isSelected) {
      _medGlowPaint
        ..color = LumenColors.cyan.withValues(alpha: 0.36)
        ..strokeWidth = 10.0;
      canvas.drawLine(Offset(-halfLen, 0), Offset(halfLen, 0), _medGlowPaint);
    }

    final barRect = Rect.fromCenter(
      center: Offset.zero,
      width: halfLen * 2.0,
      height: 7.5,
    );
    _fillPaint.shader = const LinearGradient(
      begin: Alignment.topCenter,
      end: Alignment.bottomCenter,
      colors: [LumenColors.glassEdge, LumenColors.brass, LumenColors.brassShadow],
    ).createShader(barRect);
    canvas.drawRRect(
      RRect.fromRectAndRadius(barRect, const Radius.circular(3.8)),
      _fillPaint,
    );
    _fillPaint.shader = null;

    _strokePaint
      ..shader = null
      ..color = Colors.white.withValues(alpha: 0.92)
      ..strokeWidth = 1.6;
    canvas.drawLine(Offset(-halfLen + 2, -1.7), Offset(halfLen - 2, -1.7), _strokePaint);

    _strokePaint
      ..color = LumenColors.glassEdge.withValues(alpha: 0.65)
      ..strokeWidth = 1.2;
    canvas.drawLine(Offset(-halfLen + 2, 1.7), Offset(halfLen - 2, 1.7), _strokePaint);

    _fillPaint.color = LumenColors.brassHighlight;
    canvas.drawCircle(Offset(-halfLen, 0), 3.6, _fillPaint);
    canvas.drawCircle(Offset(halfLen, 0), 3.6, _fillPaint);
    _fillPaint.color = LumenColors.obsidian;
    canvas.drawCircle(Offset.zero, 4.4, _fillPaint);
    _fillPaint.color = isSelected ? LumenColors.cyan : LumenColors.brassHighlight;
    canvas.drawCircle(Offset.zero, 2.6, _fillPaint);

    canvas.restore();
  }

  void _drawSplitter(
    Canvas canvas,
    Offset center,
    OpticPiece piece,
    double cell,
    bool isSelected,
  ) {
    final halfLen = cell * 0.42;
    canvas.save();
    canvas.translate(center.dx, center.dy);
    canvas.rotate(piece.normalizedAngle * math.pi / 180.0);

    _medGlowPaint
      ..color = LumenColors.cyan.withValues(alpha: isSelected ? 0.46 : 0.24)
      ..strokeWidth = 9.0;
    canvas.drawLine(Offset(-halfLen, 0), Offset(halfLen, 0), _medGlowPaint);

    final rect = Rect.fromCenter(
      center: Offset.zero,
      width: halfLen * 2.0,
      height: 8.5,
    );
    final pane = RRect.fromRectAndRadius(rect, const Radius.circular(4.2));
    _fillPaint
      ..shader = null
      ..color = LumenColors.glassFill;
    canvas.drawRRect(pane, _fillPaint);

    _strokePaint
      ..strokeWidth = 1.5
      ..shader = const LinearGradient(
        colors: [LumenColors.cyan, Colors.white, LumenColors.violet],
      ).createShader(rect);
    canvas.drawRRect(pane, _strokePaint);
    _strokePaint.shader = null;

    _fillPaint.color = LumenColors.cyan;
    canvas.drawCircle(Offset(-halfLen, 0), 3.4, _fillPaint);
    _fillPaint.color = LumenColors.violet;
    canvas.drawCircle(Offset(halfLen, 0), 3.4, _fillPaint);
    _strokePaint
      ..color = Colors.white
      ..strokeWidth = 1.5;
    canvas.drawCircle(Offset.zero, 4.5, _strokePaint);

    canvas.restore();
  }

  void _drawPrism(
    Canvas canvas,
    Offset center,
    OpticPiece piece,
    double cell,
    bool isSelected,
    bool isActiveRefracting,
  ) {
    final r = cell * 0.39;
    canvas.save();
    canvas.translate(center.dx, center.dy);
    canvas.rotate(piece.normalizedAngle * math.pi / 180.0);

    _buildPrismPath(_scratchPath, r);

    _softBlurFill.color = LumenColors.cyan.withValues(alpha: isSelected ? 0.30 : 0.16);
    canvas.drawPath(_scratchPath, _softBlurFill);

    // Frosted flint-glass body with internal spectral caustic dispersion sheen when active!
    final bounds = Rect.fromCircle(center: Offset.zero, radius: r);
    _fillPaint.shader = LinearGradient(
      begin: Alignment.topLeft,
      end: Alignment.bottomRight,
      colors: isActiveRefracting
          ? const [
              Color(0x52FFB547),
              Color(0x4638E8FF),
              Color(0x52FF4D8D),
            ]
          : const [
              Color(0x48E8F7FF),
              Color(0x2270C8FF),
              Color(0x38C68CFF),
            ],
    ).createShader(bounds);
    canvas.drawPath(_scratchPath, _fillPaint);
    _fillPaint.shader = null;

    // Internal refractive glass facet highlight
    final innerFacet = Path()
      ..moveTo(r, 0)
      ..lineTo(-r * 0.65, -r * 0.78)
      ..lineTo(0, 0)
      ..close();
    _fillPaint.color = Colors.white.withValues(alpha: isActiveRefracting ? 0.22 : 0.14);
    canvas.drawPath(innerFacet, _fillPaint);

    _strokePaint
      ..shader = null
      ..strokeWidth = isSelected ? 2.2 : 1.7
      ..color = isSelected ? LumenColors.cyan : LumenColors.glassEdge;
    canvas.drawPath(_scratchPath, _strokePaint);

    // Spectral dispersion direction pips at the apex (+X)
    _fillPaint.color = LumenColors.amber;
    canvas.drawCircle(Offset(r * 0.88, -3.8), 1.8, _fillPaint);
    _fillPaint.color = LumenColors.cyan;
    canvas.drawCircle(Offset(r * 1.02, 0.0), 2.0, _fillPaint);
    _fillPaint.color = LumenColors.rose;
    canvas.drawCircle(Offset(r * 0.88, 3.8), 1.8, _fillPaint);

    canvas.restore();
  }

  void _drawFilter(
    Canvas canvas,
    Offset center,
    OpticPiece piece,
    double cell,
    bool isSelected,
  ) {
    final r = cell * 0.34;
    _softBlurFill.color = piece.color.color.withValues(alpha: 0.26);
    canvas.drawCircle(center, r * 1.35, _softBlurFill);

    final bounds = Rect.fromCircle(center: center, radius: r);
    _fillPaint.shader = RadialGradient(
      center: const Alignment(-0.3, -0.3),
      colors: [
        Colors.white.withValues(alpha: 0.75),
        piece.color.color.withValues(alpha: 0.58),
        piece.color.color.withValues(alpha: 0.22),
      ],
    ).createShader(bounds);
    canvas.drawCircle(center, r * 0.84, _fillPaint);
    _fillPaint.shader = null;

    // Precision Zeiss brass optical lens bezel
    _strokePaint
      ..shader = null
      ..strokeWidth = 2.5
      ..color = isSelected ? LumenColors.cyan : LumenColors.brass;
    canvas.drawCircle(center, r * 0.90, _strokePaint);

    // 4 machined brass optical mounting lugs at N/S/E/W
    _strokePaint
      ..strokeWidth = 2.0
      ..color = isSelected ? LumenColors.cyan : LumenColors.brassHighlight;
    final lugIn = r * 0.84;
    final lugOut = r * 1.12;
    canvas.drawLine(Offset(center.dx, center.dy - lugIn), Offset(center.dx, center.dy - lugOut), _strokePaint);
    canvas.drawLine(Offset(center.dx, center.dy + lugIn), Offset(center.dx, center.dy + lugOut), _strokePaint);
    canvas.drawLine(Offset(center.dx - lugIn, center.dy), Offset(center.dx - lugOut, center.dy), _strokePaint);
    canvas.drawLine(Offset(center.dx + lugIn, center.dy), Offset(center.dx + lugOut, center.dy), _strokePaint);

    // Curved glass specular highlight
    _strokePaint
      ..strokeWidth = 1.6
      ..color = Colors.white.withValues(alpha: 0.78);
    canvas.drawArc(
      Rect.fromCircle(center: center, radius: r * 0.60),
      -2.4,
      1.1,
      false,
      _strokePaint,
    );

    if (showGlyphs) {
      _drawSpectralGlyph(canvas, center, piece.color, 5.0);
    }
  }

  void _drawCrystal(
    Canvas canvas,
    Offset center,
    OpticPiece piece,
    double cell,
    bool isSelected,
    double t,
  ) {
    final status = controller.trace.crystals[piece.id];
    final awakened = status?.isAwakened ?? false;
    final overloaded = status?.isOverloaded ?? false;
    final partial = status?.isPartiallyCharged ?? false;
    final reqCol = piece.color.color;
    final r = cell * 0.37;

    final breathe = reducedMotion
        ? 1.0
        : (0.94 + 0.08 * math.sin(t * 2 * math.pi * (awakened ? 2.0 : 1.0)));

    if (awakened) {
      _wideCrystalBlur.color = reqCol.withValues(alpha: 0.34);
      canvas.drawCircle(center, r * 1.8 * breathe, _wideCrystalBlur);
      _strokePaint
        ..shader = null
        ..strokeWidth = 1.5
        ..color = reqCol.withValues(alpha: 0.84);
      canvas.drawCircle(center, r * 1.24, _strokePaint);
    } else if (overloaded) {
      _strokePaint
        ..shader = null
        ..strokeWidth = 1.8
        ..color = LumenColors.danger.withValues(alpha: 0.88);
      _drawDashedCircle(canvas, center, r * 1.28, _strokePaint);
    } else if (partial) {
      _strokePaint
        ..shader = null
        ..strokeWidth = 1.4
        ..color = (status?.receivedColor?.color ?? reqCol).withValues(alpha: 0.72);
      canvas.drawCircle(center, r * 1.22, _strokePaint);
    }

    _scratchPath
      ..reset()
      ..moveTo(center.dx, center.dy - r)
      ..lineTo(center.dx + r * 0.78, center.dy)
      ..lineTo(center.dx, center.dy + r)
      ..lineTo(center.dx - r * 0.78, center.dy)
      ..close();

    _fillPaint
      ..shader = null
      ..color = awakened
          ? reqCol.withValues(alpha: 0.84)
          : reqCol.withValues(alpha: 0.16);
    canvas.drawPath(_scratchPath, _fillPaint);

    // Inner specular left facet
    final innerLeft = Path()
      ..moveTo(center.dx, center.dy - r)
      ..lineTo(center.dx, center.dy + r)
      ..lineTo(center.dx - r * 0.78, center.dy)
      ..close();
    _fillPaint.color = Colors.white.withValues(alpha: awakened ? 0.26 : 0.08);
    canvas.drawPath(innerLeft, _fillPaint);

    _strokePaint
      ..shader = null
      ..strokeWidth = awakened ? 2.2 : 1.7
      ..color = awakened ? Colors.white : reqCol.withValues(alpha: 0.92);
    canvas.drawPath(_scratchPath, _strokePaint);

    _fillPaint.color = awakened ? Colors.white : reqCol;
    canvas.drawCircle(center, r * (awakened ? 0.34 : 0.24), _fillPaint);

    // Composite crystal color recipe pips backed by a crisp obsidian capsule so rays never obscure them
    if (piece.color.isComposite && piece.color != SpectralColor.white) {
      final comps = piece.color.primaryComponents;
      final pillCenter = Offset(center.dx, center.dy + r + 5.2);
      final pillW = comps.length * 9.5 + 6.0;
      _fillPaint.color = LumenColors.obsidian.withValues(alpha: 0.86);
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromCenter(center: pillCenter, width: pillW, height: 10.0),
          const Radius.circular(5),
        ),
        _fillPaint,
      );
      for (var i = 0; i < comps.length; i++) {
        final offsetX = (i - (comps.length - 1) / 2.0) * 9.0;
        final pipPos = Offset(pillCenter.dx + offsetX, pillCenter.dy);
        final lit = status != null && (status.receivedMask & comps[i].mask) != 0;
        _fillPaint.color = comps[i].color.withValues(alpha: lit ? 1.0 : 0.42);
        canvas.drawCircle(pipPos, 3.0, _fillPaint);
        if (lit) {
          _fillPaint.color = Colors.white;
          canvas.drawCircle(pipPos, 1.2, _fillPaint);
        }
      }
    }

    // Colorblind-safe spectral glyph tucked cleanly at 45° NW corner (clear of cardinal rays & neighbors!)
    if (showGlyphs) {
      _drawSpectralGlyph(
        canvas,
        Offset(center.dx - r * 0.86, center.dy - r * 0.86),
        piece.color,
        4.6,
      );
    }

    if (isSelected) {
      _strokePaint
        ..shader = null
        ..strokeWidth = 1.5
        ..color = LumenColors.cyan.withValues(alpha: 0.8);
      canvas.drawCircle(center, r * 1.38, _strokePaint);
    }
  }

  void _drawOccluder(Canvas canvas, Offset center, double cell) {
    final half = cell * 0.36;
    final rect = Rect.fromCenter(center: center, width: half * 2, height: half * 2);
    final rrect = RRect.fromRectAndRadius(rect, const Radius.circular(6));
    _fillPaint.shader = const LinearGradient(
      begin: Alignment.topLeft,
      end: Alignment.bottomRight,
      colors: [Color(0xFF28344A), Color(0xFF131A29), Color(0xFF0A0E17)],
    ).createShader(rect);
    canvas.drawRRect(rrect, _fillPaint);
    _fillPaint.shader = null;

    _strokePaint
      ..shader = null
      ..color = const Color(0xFF070A12).withValues(alpha: 0.7)
      ..strokeWidth = 1.5;
    for (var i = -1; i <= 1; i++) {
      final d = i * half * 0.45;
      canvas.drawLine(
        Offset(center.dx - half * 0.55, center.dy + d - 2),
        Offset(center.dx + half * 0.55, center.dy + d + 2),
        _strokePaint,
      );
    }
    _strokePaint
      ..color = const Color(0xFF3E4F6E)
      ..strokeWidth = 1.2;
    canvas.drawRRect(rrect, _strokePaint);
  }

  void _paintOrbitalProtractor(Canvas canvas, BenchViewport vp) {
    final sel = controller.selectedPiece;
    if (sel == null || (!sel.rotatable && !controller.isSandbox)) return;
    if (sel.type == OpticType.filter ||
        sel.type == OpticType.crystal ||
        sel.type == OpticType.occluder) {
      return;
    }

    final center = vp.gridToScreen(sel.x, sel.y);
    final ringR = vp.orbitalRingRadius;

    _strokePaint
      ..shader = null
      ..strokeWidth = 1.4
      ..color = LumenColors.cyan.withValues(alpha: 0.36);
    canvas.drawCircle(center, ringR, _strokePaint);

    // 16 precision vernier ticks around the ring (every 22.5°)
    for (var i = 0; i < 16; i++) {
      final rad = (i * 22.5) * math.pi / 180.0;
      final isMajor = i % 2 == 0;
      final inner = ringR - (isMajor ? 6.0 : 3.2);
      final outer = ringR + (isMajor ? 2.5 : 1.0);
      _strokePaint
        ..strokeWidth = 1.2
        ..color = (isMajor ? LumenColors.brass : LumenColors.inkMuted)
            .withValues(alpha: isMajor ? 0.75 : 0.45);
      canvas.drawLine(
        Offset(center.dx + math.cos(rad) * inner, center.dy + math.sin(rad) * inner),
        Offset(center.dx + math.cos(rad) * outer, center.dy + math.sin(rad) * outer),
        _strokePaint,
      );
    }

    final rad = sel.normalizedAngle * math.pi / 180.0;
    final knobPos = Offset(
      center.dx + math.cos(rad) * ringR,
      center.dy + math.sin(rad) * ringR,
    );
    _softBlurFill.color = LumenColors.cyan.withValues(alpha: 0.28);
    canvas.drawCircle(knobPos, 11.0, _softBlurFill);
    _fillPaint
      ..shader = null
      ..color = LumenColors.obsidian;
    canvas.drawCircle(knobPos, 8.2, _fillPaint);
    _strokePaint
      ..strokeWidth = 2.0
      ..color = LumenColors.brassHighlight;
    canvas.drawCircle(knobPos, 8.2, _strokePaint);
    _fillPaint.color = LumenColors.cyan;
    canvas.drawCircle(knobPos, 3.2, _fillPaint);

    // Collision-aware & angle-aware cached degree badge placement!
    final degText = sel.normalizedAngle % 1 == 0
        ? '${sel.normalizedAngle.toInt()}°'
        : '${sel.normalizedAngle.toStringAsFixed(1)}°';
    final tp = _degreePainter(degText);
    final labelOffset = _chooseUnobstructedLabelPos(center, knobPos, ringR, sel.id, vp, tp.size);

    final pillRect = RRect.fromRectAndRadius(
      Rect.fromCenter(
        center: labelOffset,
        width: tp.width + 14,
        height: tp.height + 6,
      ),
      const Radius.circular(8),
    );
    _fillPaint.color = LumenColors.surfaceElevated.withValues(alpha: 0.94);
    canvas.drawRRect(pillRect, _fillPaint);
    _strokePaint
      ..strokeWidth = 1.0
      ..color = LumenColors.borderGlow;
    canvas.drawRRect(pillRect, _strokePaint);
    tp.paint(
      canvas,
      Offset(labelOffset.dx - tp.width / 2, labelOffset.dy - tp.height / 2),
    );
  }

  /// Evaluates 4 cardinal anchor candidates around the Orbital Protractor Ring
  /// and selects the spot furthest from both the vernier knob and any neighboring
  /// optical piece while staying cleanly inside the viewport.
  Offset _chooseUnobstructedLabelPos(
    Offset center,
    Offset knobPos,
    double ringR,
    String selId,
    BenchViewport vp,
    Size textSize,
  ) {
    final halfW = textSize.width * 0.5 + 10;
    final halfH = textSize.height * 0.5 + 6;
    final candidates = [
      Offset(center.dx, center.dy + ringR + 18), // South (default when knob is North)
      Offset(center.dx, center.dy - ringR - 18), // North
      Offset(center.dx + ringR + halfW + 4, center.dy), // East
      Offset(center.dx - ringR - halfW - 4, center.dy), // West
    ];

    Offset best = candidates.first;
    var bestScore = -1e9;

    for (final raw in candidates) {
      final pos = Offset(
        raw.dx.clamp(vp.boardRect.left + halfW, vp.boardRect.right - halfW),
        raw.dy.clamp(vp.boardRect.top + halfH, vp.boardRect.bottom - halfH),
      );
      // Must stay well clear of the vernier knob!
      final knobDist = (pos - knobPos).distance;
      var score = knobDist.clamp(0.0, 90.0);
      if (knobDist < 34.0) score -= 220.0;

      // Penalize proximity to any other piece on the bench.
      for (final p in controller.pieces) {
        if (p.id == selId) continue;
        final pc = vp.gridToScreen(p.x, p.y);
        final d = (pos - pc).distance;
        if (d < vp.cellSize * 0.85) {
          score -= (vp.cellSize * 0.85 - d) * 4.5;
        }
      }

      // Slight preference for top/bottom symmetry when equally unobstructed.
      if ((pos.dx - center.dx).abs() < 1.0) score += 8.0;

      if (score > bestScore) {
        bestScore = score;
        best = pos;
      }
    }
    return best;
  }

  void _buildPrismPath(Path path, double r) {
    path
      ..reset()
      ..moveTo(r, 0)
      ..lineTo(-r * 0.72, -r * 0.84)
      ..lineTo(-r * 0.72, r * 0.84)
      ..close();
  }

  void _drawSpectralGlyph(
    Canvas canvas,
    Offset c,
    SpectralColor color,
    double s,
  ) {
    _fillPaint
      ..shader = null
      ..color = LumenColors.obsidian.withValues(alpha: 0.90);
    _strokePaint
      ..shader = null
      ..color = color.color
      ..strokeWidth = 1.4;

    switch (color) {
      case SpectralColor.amber:
        _scratchPath
          ..reset()
          ..moveTo(c.dx, c.dy - s)
          ..lineTo(c.dx + s * 0.9, c.dy + s * 0.75)
          ..lineTo(c.dx - s * 0.9, c.dy + s * 0.75)
          ..close();
        canvas.drawPath(_scratchPath, _fillPaint);
        canvas.drawPath(_scratchPath, _strokePaint);
        break;
      case SpectralColor.cyan:
        _scratchPath
          ..reset()
          ..moveTo(c.dx, c.dy - s)
          ..lineTo(c.dx + s, c.dy)
          ..lineTo(c.dx, c.dy + s)
          ..lineTo(c.dx - s, c.dy)
          ..close();
        canvas.drawPath(_scratchPath, _fillPaint);
        canvas.drawPath(_scratchPath, _strokePaint);
        break;
      case SpectralColor.rose:
        _scratchPath.reset();
        for (var i = 0; i < 6; i++) {
          final a = (i * 60.0 - 30.0) * math.pi / 180.0;
          final px = c.dx + math.cos(a) * s;
          final py = c.dy + math.sin(a) * s;
          if (i == 0) {
            _scratchPath.moveTo(px, py);
          } else {
            _scratchPath.lineTo(px, py);
          }
        }
        _scratchPath.close();
        canvas.drawPath(_scratchPath, _fillPaint);
        canvas.drawPath(_scratchPath, _strokePaint);
        break;
      case SpectralColor.emerald:
        _scratchPath.reset();
        for (var i = 0; i < 8; i++) {
          final rad = i.isEven ? s * 1.15 : s * 0.45;
          final a = i * math.pi / 4;
          final px = c.dx + math.cos(a) * rad;
          final py = c.dy + math.sin(a) * rad;
          if (i == 0) {
            _scratchPath.moveTo(px, py);
          } else {
            _scratchPath.lineTo(px, py);
          }
        }
        _scratchPath.close();
        canvas.drawPath(_scratchPath, _fillPaint);
        canvas.drawPath(_scratchPath, _strokePaint);
        break;
      case SpectralColor.violet:
        canvas.drawCircle(c, s * 0.95, _fillPaint);
        canvas.drawCircle(c, s * 0.95, _strokePaint);
        _fillPaint.color = color.color;
        canvas.drawCircle(c, s * 0.35, _fillPaint);
        break;
      case SpectralColor.coral:
        final rect = Rect.fromCenter(center: c, width: s * 1.6, height: s * 1.6);
        canvas.drawRect(rect, _fillPaint);
        canvas.drawRect(rect, _strokePaint);
        break;
      case SpectralColor.white:
        canvas.drawCircle(c, s * 0.85, _fillPaint);
        canvas.drawCircle(c, s * 0.85, _strokePaint);
        break;
    }
  }

  void _drawDashedCircle(Canvas canvas, Offset center, double radius, Paint paint) {
    const dashes = 14;
    const step = (2 * math.pi) / dashes;
    final oval = Rect.fromCircle(center: center, radius: radius);
    for (var i = 0; i < dashes; i++) {
      canvas.drawArc(oval, i * step, step * 0.55, false, paint);
    }
  }

  double _distSqToSegment(
    double px,
    double py,
    double ax,
    double ay,
    double bx,
    double by,
  ) {
    final abx = bx - ax;
    final aby = by - ay;
    final lenSq = abx * abx + aby * aby;
    if (lenSq < 1e-6) {
      final dx = px - ax;
      final dy = py - ay;
      return dx * dx + dy * dy;
    }
    final t = (((px - ax) * abx + (py - ay) * aby) / lenSq).clamp(0.0, 1.0);
    final projX = ax + abx * t;
    final projY = ay + aby * t;
    final dx = px - projX;
    final dy = py - projY;
    return dx * dx + dy * dy;
  }

  @override
  bool shouldRepaint(covariant OpticalBenchPainter oldDelegate) {
    return oldDelegate.controller != controller ||
        oldDelegate.showGlyphs != showGlyphs ||
        oldDelegate.reducedMotion != reducedMotion ||
        oldDelegate.minimalChrome != minimalChrome;
  }
}
