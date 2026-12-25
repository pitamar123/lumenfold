import 'package:flutter/foundation.dart';
import '../../core/optics/optical_models.dart';
import '../../core/optics/ray_tracer.dart';
import '../../core/optics/spectral_color.dart';
import 'app_controller.dart';

/// Pure-Dart interactive state controller for any optical bench
/// (Campaign Puzzle, Daily Refraction, Sanctuary Live Sculpture, or Light Loom).
class BenchController extends ChangeNotifier {
  BenchController({
    required this.cols,
    required this.rows,
    required List<OpticPiece> initialPieces,
    required AppController app,
    this.level,
    this.isSandbox = false,
    this.onSolved,
    this.onPiecesChanged,
  })  : _app = app,
        _initialPieces = List<OpticPiece>.from(initialPieces),
        _pieces = _dedupeIds(initialPieces) {
    _sandboxCounter = _computeInitialCounter(_pieces);
    _retrace(playAudio: false);
    if (level != null) {
      _selectFirstInteractive();
    }
  }

  static const int maxSandboxPieces = 26;

  final int cols;
  final int rows;
  final AppController _app;
  final PuzzleLevel? level;
  final bool isSandbox;
  final void Function(int moves)? onSolved;
  final void Function(List<OpticPiece> pieces)? onPiecesChanged;

  final List<OpticPiece> _initialPieces;
  List<OpticPiece> _pieces;
  final List<({List<OpticPiece> pieces, int moves, String? lastMovedId})>
      _undoStack = [];

  late TraceResult _trace;
  Set<String> _awakenedIds = {};
  String? _selectedId;
  String? _lastMovedPieceId;
  PieceTarget? _activeHint;
  int _moves = 0;
  bool _hasCompleted = false;
  bool _isDragging = false;
  int _sandboxCounter = 1;

  List<OpticPiece> get pieces => List.unmodifiable(_pieces);
  TraceResult get trace => _trace;
  String? get selectedId => _selectedId;
  PieceTarget? get activeHint => _activeHint;
  int get moves => _moves;
  bool get hasCompleted => _hasCompleted;
  bool get canUndo => _undoStack.isNotEmpty;
  bool get isDragging => _isDragging;
  bool get isModified => _moves > 0 || !_sameLayout(_pieces, _initialPieces);
  bool get isAtSandboxCapacity => _pieces.length >= maxSandboxPieces;

  OpticPiece? get selectedPiece {
    if (_selectedId == null) return null;
    for (final p in _pieces) {
      if (p.id == _selectedId) return p;
    }
    return null;
  }

  static List<OpticPiece> _dedupeIds(List<OpticPiece> input) {
    final seen = <String>{};
    var fixIdx = 1;
    return input.map((p) {
      if (seen.add(p.id)) return p;
      var candidate = '${p.id}_u${fixIdx++}';
      while (!seen.add(candidate)) {
        candidate = '${p.id}_u${fixIdx++}';
      }
      return p.copyWith(id: candidate);
    }).toList();
  }

  static int _computeInitialCounter(List<OpticPiece> pieces) {
    var maxNum = 0;
    final regex = RegExp(r'(\d+)$');
    for (final p in pieces) {
      final m = regex.firstMatch(p.id);
      if (m != null) {
        final v = int.tryParse(m.group(1)!) ?? 0;
        if (v > maxNum) maxNum = v;
      }
    }
    return maxNum + 1;
  }

  void _selectFirstInteractive() {
    for (final p in _pieces) {
      if (p.isInteractive) {
        _selectedId = p.id;
        return;
      }
    }
    _selectedId = null;
  }

  void selectPiece(String? id) {
    if (_selectedId == id) return;
    _selectedId = id;
    if (id != null) {
      final p = selectedPiece;
      if (p != null) {
        _app.playDetent(pan: _panForX(p.x));
      }
    }
    notifyListeners();
  }

  void beginInteraction() {
    if (_hasCompleted && !isSandbox) return;
    _isDragging = true;
    _pushUndoSnapshot();
  }

  /// Finalizes a pan/drag/orbital interaction cleanly:
  /// - If [revertOnCancel] is true, reverts any partial mutation atomically.
  /// - Otherwise, if the board layout actually changed, ALWAYS counts 1 move,
  ///   persists sandbox changes, and checks win condition (eliminating 0-move exploits).
  void endInteraction({bool revertOnCancel = false}) {
    if (!_isDragging) return;
    _isDragging = false;
    if (_undoStack.isEmpty) {
      notifyListeners();
      return;
    }

    final entry = _undoStack.last;
    final changed = !_sameLayout(entry.pieces, _pieces);

    if (revertOnCancel) {
      _undoStack.removeLast();
      if (changed) {
        _pieces = entry.pieces;
        _moves = entry.moves;
        _lastMovedPieceId = entry.lastMovedId;
        _retrace(playAudio: false);
      }
      notifyListeners();
      return;
    }

    if (!changed) {
      _undoStack.removeLast();
    } else {
      _moves++;
      _lastMovedPieceId = null; // Distinct drags always start fresh move boundaries.
      _activeHint = null;
      onPiecesChanged?.call(_pieces);
      _checkSolved();
    }
    notifyListeners();
  }

  void rotatePieceTo(
    String id,
    double targetDeg, {
    bool snap = true,
    bool recordMove = false,
  }) {
    if (_hasCompleted && !isSandbox) return;
    final idx = _pieces.indexWhere((p) => p.id == id);
    if (idx < 0) return;
    final current = _pieces[idx];
    if (!current.rotatable && !isSandbox) return;

    final nextAngle = snap
        ? snapAngle(targetDeg, current.snapStepDeg)
        : normalizeAngle(targetDeg);
    if ((nextAngle - current.normalizedAngle).abs() < 1e-3) return;

    if (recordMove) {
      _pushUndoSnapshot();
      // Coalesce consecutive button nudges on the SAME piece into 1 move so
      // accessible dock buttons have 100% fair Par parity with Orbital Ring drags!
      if (_lastMovedPieceId != id) {
        _moves++;
        _lastMovedPieceId = id;
      }
      _activeHint = null;
    }

    _pieces[idx] = current.copyWith(angleDeg: nextAngle);
    _app.playDetent(pan: _panForX(current.x));
    _retrace(playAudio: true);
    if (recordMove) {
      onPiecesChanged?.call(_pieces);
      _checkSolved();
    }
    notifyListeners();
  }

  void nudgeSelectedAngle(int directionSteps) {
    final sel = selectedPiece;
    if (sel == null) return;
    if (!sel.rotatable && !isSandbox) return;
    final nextAngle = normalizeAngle(
      sel.normalizedAngle + sel.snapStepDeg * directionSteps,
    );
    rotatePieceTo(sel.id, nextAngle, snap: true, recordMove: true);
  }

  void movePieceToGrid(String id, double rawX, double rawY) {
    if (_hasCompleted && !isSandbox) return;
    final idx = _pieces.indexWhere((p) => p.id == id);
    if (idx < 0) return;
    final current = _pieces[idx];
    if (!current.movable && !isSandbox) return;

    final gx = rawX.round().clamp(0, cols - 1).toDouble();
    final gy = rawY.round().clamp(0, rows - 1).toDouble();
    if ((gx - current.x).abs() < 1e-3 && (gy - current.y).abs() < 1e-3) return;

    final occupied = _pieces.any(
      (p) => p.id != id && (p.x - gx).abs() < 0.45 && (p.y - gy).abs() < 0.45,
    );
    if (occupied) return;

    _pieces[idx] = current.copyWith(x: gx, y: gy);
    _app.playSnap(pan: _panForX(gx));
    _retrace(playAudio: true);
    notifyListeners();
  }

  void undo() {
    if (_undoStack.isEmpty || (_hasCompleted && !isSandbox)) return;
    final entry = _undoStack.removeLast();
    _pieces = entry.pieces;
    _moves = entry.moves;
    _lastMovedPieceId = entry.lastMovedId;
    _activeHint = null;
    if (_selectedId != null && !_pieces.any((p) => p.id == _selectedId)) {
      _selectedId = null;
    }
    _app.playDetent();
    _retrace(playAudio: false);
    onPiecesChanged?.call(_pieces);
    notifyListeners();
  }

  void reset() {
    _app.cancelPendingAudio();
    _undoStack.clear();
    _pieces = List<OpticPiece>.from(_initialPieces);
    _moves = 0;
    _lastMovedPieceId = null;
    _hasCompleted = false;
    _activeHint = null;
    if (level != null) {
      _selectFirstInteractive();
    } else {
      _selectedId = null;
    }
    _app.playSnap();
    _retrace(playAudio: false);
    onPiecesChanged?.call(_pieces);
    notifyListeners();
  }

  void showHint() {
    final lvl = level;
    if (lvl == null || _hasCompleted) return;
    for (final target in lvl.solution) {
      final current = _pieces.where((p) => p.id == target.id).firstOrNull;
      if (current == null) continue;
      final posMismatch = (current.x - target.x).abs() > 0.25 ||
          (current.y - target.y).abs() > 0.25;
      final sym = current.type == OpticType.mirror ||
          current.type == OpticType.splitter;
      final angMismatch = angularDistance(
            current.normalizedAngle,
            target.angleDeg,
            symmetric180: sym,
          ) >
          5.0;
      if (posMismatch || angMismatch) {
        _activeHint = target;
        _selectedId = current.id;
        _app.playDetent(pan: _panForX(target.x));
        notifyListeners();
        return;
      }
    }
  }

  // --- Sandbox (Light Loom) Operations ---

  bool addSandboxPiece(
    OpticType type, {
    SpectralColor color = SpectralColor.white,
  }) {
    if (!isSandbox || isAtSandboxCapacity) return false;
    final centerCol = cols ~/ 2;
    final centerRow = rows ~/ 2;

    (int, int)? findFreeSpot(int minC, int maxC, int minR, int maxR) {
      (int, int)? best;
      var bestDist = 9999;
      for (var r = minR; r <= maxR; r++) {
        for (var c = minC; c <= maxC; c++) {
          final busy = _pieces.any(
            (p) => (p.x - c).abs() < 0.45 && (p.y - r).abs() < 0.45,
          );
          if (!busy) {
            final dist = (c - centerCol).abs() + (r - centerRow).abs();
            if (dist < bestDist) {
              bestDist = dist;
              best = (c, r);
            }
          }
        }
      }
      return best;
    }

    // Prefer interior cells first, then fall back cleanly to outer border cells.
    final spot = findFreeSpot(1, cols - 2, 1, rows - 2) ??
        findFreeSpot(0, cols - 1, 0, rows - 1);
    if (spot == null) return false;

    _pushUndoSnapshot();
    String id;
    do {
      id = 'loom_${type.name}_${_sandboxCounter++}';
    } while (_pieces.any((p) => p.id == id));

    final defaultColor = switch (type) {
      OpticType.filter =>
        color == SpectralColor.white ? SpectralColor.cyan : color,
      OpticType.crystal => color,
      OpticType.emitter => color,
      _ => SpectralColor.white,
    };
    final piece = OpticPiece(
      id: id,
      type: type,
      x: spot.$1.toDouble(),
      y: spot.$2.toDouble(),
      angleDeg:
          type == OpticType.mirror || type == OpticType.splitter ? 45 : 0,
      color: defaultColor,
      movable: true,
      rotatable: type != OpticType.filter &&
          type != OpticType.crystal &&
          type != OpticType.occluder,
    );
    _pieces.add(piece);
    _selectedId = id;
    _app.playSnap(pan: _panForX(piece.x));
    _retrace(playAudio: true);
    onPiecesChanged?.call(_pieces);
    notifyListeners();
    return true;
  }

  void cycleSelectedColor() {
    if (!isSandbox) return;
    final sel = selectedPiece;
    if (sel == null) return;
    if (sel.type != OpticType.emitter &&
        sel.type != OpticType.filter &&
        sel.type != OpticType.crystal) {
      return;
    }
    final palette = sel.type == OpticType.filter
        ? const [SpectralColor.amber, SpectralColor.cyan, SpectralColor.rose]
        : SpectralColor.values;
    final curIdx = palette.indexOf(sel.color);
    final next = palette[(curIdx + 1) % palette.length];
    final idx = _pieces.indexWhere((p) => p.id == sel.id);
    if (idx < 0) return;
    _pushUndoSnapshot();
    _pieces[idx] = sel.copyWith(color: next);
    _app.playDetent(pan: _panForX(sel.x));
    _retrace(playAudio: true);
    onPiecesChanged?.call(_pieces);
    notifyListeners();
  }

  void deleteSelected() {
    if (!isSandbox || _selectedId == null) return;
    _pushUndoSnapshot();
    _pieces.removeWhere((p) => p.id == _selectedId);
    _selectedId = null;
    _app.playSnap();
    _retrace(playAudio: false);
    onPiecesChanged?.call(_pieces);
    notifyListeners();
  }

  void loadPresetPieces(List<OpticPiece> presetPieces) {
    if (!isSandbox) return;
    _pushUndoSnapshot();
    _pieces = _dedupeIds(presetPieces);
    final nextCounter = _computeInitialCounter(_pieces);
    if (nextCounter > _sandboxCounter) _sandboxCounter = nextCounter;
    _selectedId = null;
    _app.playSnap();
    _retrace(playAudio: true);
    onPiecesChanged?.call(_pieces);
    notifyListeners();
  }

  void clearSandbox() {
    if (!isSandbox) return;
    _pushUndoSnapshot();
    _pieces = const [
      OpticPiece(
        id: 'loom_base_emitter',
        type: OpticType.emitter,
        x: 1,
        y: 4,
        angleDeg: 0,
        color: SpectralColor.white,
        movable: true,
        rotatable: true,
      ),
    ];
    _selectedId = 'loom_base_emitter';
    _app.playSnap();
    _retrace(playAudio: false);
    onPiecesChanged?.call(_pieces);
    notifyListeners();
  }

  void _retrace({required bool playAudio}) {
    _trace = RayTracer.trace(pieces: _pieces, cols: cols, rows: rows);
    final nowAwakened = <String>{};
    for (final entry in _trace.crystals.entries) {
      if (entry.value.isAwakened) {
        nowAwakened.add(entry.key);
        if (playAudio && !_awakenedIds.contains(entry.key)) {
          final crystalPiece =
              _pieces.where((p) => p.id == entry.key).firstOrNull;
          final pan = crystalPiece != null ? _panForX(crystalPiece.x) : 0.0;
          _app.playCrystalAwaken(entry.value.requiredColor.harmonicHz, pan: pan);
        }
      }
    }
    _awakenedIds = nowAwakened;
  }

  void _checkSolved() {
    if (isSandbox || level == null || _hasCompleted) return;
    if (_trace.isSolved) {
      _hasCompleted = true;
      _activeHint = null;
      _selectedId = null;
      if (_moves < 1) _moves = 1;
      _app.playVictoryChord();
      onSolved?.call(_moves);
    }
  }

  void _pushUndoSnapshot() {
    _undoStack.add((
      pieces: List<OpticPiece>.from(_pieces),
      moves: _moves,
      lastMovedId: _lastMovedPieceId,
    ));
    if (_undoStack.length > 48) {
      _undoStack.removeAt(0);
    }
  }

  bool _sameLayout(List<OpticPiece> a, List<OpticPiece> b) {
    if (a.length != b.length) return false;
    for (var i = 0; i < a.length; i++) {
      final pa = a[i];
      final pb = b[i];
      if (pa.id != pb.id ||
          (pa.x - pb.x).abs() > 1e-3 ||
          (pa.y - pb.y).abs() > 1e-3 ||
          (pa.normalizedAngle - pb.normalizedAngle).abs() > 1e-2 ||
          pa.color != pb.color) {
        return false;
      }
    }
    return true;
  }

  double _panForX(double x) {
    if (cols <= 1) return 0.0;
    return ((x / (cols - 1)) * 2.0 - 1.0).clamp(-0.85, 0.85);
  }
}
