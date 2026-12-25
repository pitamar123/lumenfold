import 'dart:math' as math;
import 'package:flutter/material.dart';
import '../../../core/optics/optical_models.dart';
import '../bench_controller.dart';
import '../canvas/bench_viewport.dart';
import '../canvas/optical_bench_painter.dart';

enum _DragMode { none, move, rotate }

/// Interactive 120Hz optical bench widget with split static/dynamic RepaintBoundary
/// layers, cached Listenable.merge, live accessibility Semantics, and non-hijacking
/// Orbital Protractor Ring hit-testing.
class OpticalBenchView extends StatefulWidget {
  const OpticalBenchView({
    super.key,
    required this.controller,
    required this.showGlyphs,
    required this.reducedMotion,
    this.minimalChrome = false,
  });

  final BenchController controller;
  final bool showGlyphs;
  final bool reducedMotion;
  final bool minimalChrome;

  @override
  State<OpticalBenchView> createState() => _OpticalBenchViewState();
}

class _OpticalBenchViewState extends State<OpticalBenchView>
    with SingleTickerProviderStateMixin {
  late final AnimationController _anim;
  late Listenable _repaintListenable;
  _DragMode _dragMode = _DragMode.none;
  String? _activePieceId;

  @override
  void initState() {
    super.initState();
    _anim = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 6),
    );
    _repaintListenable = Listenable.merge([widget.controller, _anim]);
    if (!widget.reducedMotion) {
      _anim.repeat();
    }
  }

  @override
  void didUpdateWidget(covariant OpticalBenchView oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.controller != widget.controller) {
      _repaintListenable = Listenable.merge([widget.controller, _anim]);
    }
    _syncAnimationState();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _syncAnimationState();
  }

  void _syncAnimationState() {
    final disableAnim =
        widget.reducedMotion || MediaQuery.disableAnimationsOf(context);
    if (disableAnim) {
      if (_anim.isAnimating) _anim.stop();
      _anim.value = 0.25;
    } else if (!_anim.isAnimating) {
      _anim.repeat();
    }
  }

  @override
  void dispose() {
    _anim.dispose();
    super.dispose();
  }

  BenchViewport _viewportFor(Size size) {
    return BenchViewport.forBench(
      size: size,
      cols: widget.controller.cols,
      rows: widget.controller.rows,
      minimalChrome: widget.minimalChrome,
    );
  }

  OpticPiece? _hitTestPiece(
    Offset localPos,
    BenchViewport vp, {
    String? excludeId,
    double? maxRadiusOverride,
  }) {
    OpticPiece? best;
    var bestDist = maxRadiusOverride ?? math.max(vp.cellSize * 0.46, 22.0);
    for (final p in widget.controller.pieces) {
      if (p.id == excludeId) continue;
      if (!p.isInteractive && !widget.controller.isSandbox) continue;
      final c = vp.gridToScreen(p.x, p.y);
      final d = (localPos - c).distance;
      if (d < bestDist) {
        bestDist = d;
        best = p;
      }
    }
    return best;
  }

  bool _isRotatableOptic(OpticPiece p) {
    if (!p.rotatable && !widget.controller.isSandbox) return false;
    return p.type != OpticType.filter &&
        p.type != OpticType.crystal &&
        p.type != OpticType.occluder;
  }

  /// Checks whether [localPos] grabs the Orbital Protractor Ring or its vernier knob,
  /// without stealing taps/drags aimed at the piece's own movable center or adjacent pieces.
  bool _hitTestOrbitalRing(Offset localPos, OpticPiece sel, BenchViewport vp) {
    if (!_isRotatableOptic(sel)) return false;
    final c = vp.gridToScreen(sel.x, sel.y);
    final ringR = vp.orbitalRingRadius;
    final rad = sel.normalizedAngle * math.pi / 180.0;
    final knobPos = Offset(c.dx + math.cos(rad) * ringR, c.dy + math.sin(rad) * ringR);

    // Direct grab of the brass vernier knob always rotates.
    if ((localPos - knobPos).distance <= 20.0) return true;

    // Never steal center drags on movable pieces.
    final distCenter = (localPos - c).distance;
    if ((sel.movable || widget.controller.isSandbox) &&
        distCenter < vp.cellSize * 0.38) {
      return false;
    }

    // Never hijack taps directly over a neighboring interactive optic's center.
    final neighbor = _hitTestPiece(
      localPos,
      vp,
      excludeId: sel.id,
      maxRadiusOverride: vp.cellSize * 0.40,
    );
    if (neighbor != null) return false;

    return distCenter >= ringR - 12.0 && distCenter <= ringR + 18.0;
  }

  void _onPanStart(DragStartDetails details, Size size) {
    if (widget.controller.hasCompleted && !widget.controller.isSandbox) return;
    final vp = _viewportFor(size);
    final pos = details.localPosition;

    // 1. Check Orbital Protractor Ring / vernier knob (collision-safe against neighbors & core).
    final sel = widget.controller.selectedPiece;
    if (sel != null && _hitTestOrbitalRing(pos, sel, vp)) {
      _activePieceId = sel.id;
      _dragMode = _DragMode.rotate;
      widget.controller.beginInteraction();
      _applyOrbitalRotation(pos, sel, vp);
      return;
    }

    // 2. Otherwise hit-test interactive optics.
    final hit = _hitTestPiece(pos, vp, maxRadiusOverride: math.max(vp.cellSize * 0.56, 26.0));
    if (hit == null) {
      _activePieceId = null;
      _dragMode = _DragMode.none;
      widget.controller.selectPiece(null);
      return;
    }

    widget.controller.selectPiece(hit.id);
    _activePieceId = hit.id;

    final canMove = hit.movable || widget.controller.isSandbox;
    final canRotate = _isRotatableOptic(hit);

    if (canMove) {
      _dragMode = _DragMode.move;
      widget.controller.beginInteraction();
    } else if (canRotate) {
      _dragMode = _DragMode.rotate;
      widget.controller.beginInteraction();
    } else {
      _dragMode = _DragMode.none;
    }
  }

  void _onPanUpdate(DragUpdateDetails details, Size size) {
    final id = _activePieceId;
    if (id == null || _dragMode == _DragMode.none) return;
    final pos = details.localPosition;
    final vp = _viewportFor(size);
    final piece =
        widget.controller.pieces.where((p) => p.id == id).firstOrNull;
    if (piece == null) return;

    if (_dragMode == _DragMode.move) {
      final gridPos = vp.screenToGrid(pos);
      widget.controller.movePieceToGrid(id, gridPos.dx, gridPos.dy);
    } else if (_dragMode == _DragMode.rotate) {
      _applyOrbitalRotation(pos, piece, vp);
    }
  }

  void _onPanEnd(DragEndDetails details) {
    if (_dragMode != _DragMode.none) {
      widget.controller.endInteraction();
    }
    _dragMode = _DragMode.none;
    _activePieceId = null;
  }

  void _onPanCancel() {
    if (_dragMode != _DragMode.none) {
      widget.controller.endInteraction(revertOnCancel: true);
    }
    _dragMode = _DragMode.none;
    _activePieceId = null;
  }

  void _onTapUp(TapUpDetails details, Size size) {
    if (widget.controller.hasCompleted && !widget.controller.isSandbox) return;
    final vp = _viewportFor(size);
    final pos = details.localPosition;

    final sel = widget.controller.selectedPiece;
    if (sel != null && _hitTestOrbitalRing(pos, sel, vp)) {
      final c = vp.gridToScreen(sel.x, sel.y);
      final deg = math.atan2(pos.dy - c.dy, pos.dx - c.dx) * 180.0 / math.pi;
      widget.controller.rotatePieceTo(sel.id, deg, snap: true, recordMove: true);
      return;
    }

    final hit = _hitTestPiece(pos, vp, maxRadiusOverride: math.max(vp.cellSize * 0.56, 26.0));
    if (hit == null) {
      widget.controller.selectPiece(null);
      return;
    }

    if (widget.controller.selectedId == hit.id && _isRotatableOptic(hit)) {
      widget.controller.nudgeSelectedAngle(1);
    } else {
      widget.controller.selectPiece(hit.id);
    }
  }

  void _applyOrbitalRotation(Offset pos, OpticPiece piece, BenchViewport vp) {
    final c = vp.gridToScreen(piece.x, piece.y);
    final delta = pos - c;
    if (delta.distance < 10.0) return;
    final deg = math.atan2(delta.dy, delta.dx) * 180.0 / math.pi;
    widget.controller.rotatePieceTo(piece.id, deg, snap: true, recordMove: false);
  }

  @override
  Widget build(BuildContext context) {
    final disableAnim =
        widget.reducedMotion || MediaQuery.disableAnimationsOf(context);

    final benchCanvas = LayoutBuilder(
      builder: (context, constraints) {
        final size = constraints.biggest;
        return GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTapUp: (d) => _onTapUp(d, size),
          onPanStart: (d) => _onPanStart(d, size),
          onPanUpdate: (d) => _onPanUpdate(d, size),
          onPanEnd: _onPanEnd,
          onPanCancel: _onPanCancel,
          child: Stack(
            fit: StackFit.expand,
            children: [
              RepaintBoundary(
                child: CustomPaint(
                  size: size,
                  painter: StaticOpticalBenchPainter(
                    cols: widget.controller.cols,
                    rows: widget.controller.rows,
                    minimalChrome: widget.minimalChrome,
                  ),
                ),
              ),
              RepaintBoundary(
                child: CustomPaint(
                  size: size,
                  painter: OpticalBenchPainter(
                    controller: widget.controller,
                    pulse: _anim,
                    showGlyphs: widget.showGlyphs,
                    reducedMotion: disableAnim,
                    minimalChrome: widget.minimalChrome,
                    repaint: _repaintListenable,
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );

    // Live TalkBack Semantics wrapper listens to discrete bench updates without rebuilding the painters.
    return ListenableBuilder(
      listenable: widget.controller,
      child: benchCanvas,
      builder: (context, child) {
        final trace = widget.controller.trace;
        final sel = widget.controller.selectedPiece;
        final selDesc = sel != null
            ? ', selected ${sel.type.name} at ${sel.normalizedAngle.toStringAsFixed(0)} degrees'
            : '';
        return Semantics(
          label:
              'Optical bench, ${trace.awakenedCrystals} of ${trace.totalCrystals} crystals awakened$selDesc',
          hint: 'Tap an optic to select, drag to move, or turn the orbital ring to rotate',
          child: child,
        );
      },
    );
  }
}
