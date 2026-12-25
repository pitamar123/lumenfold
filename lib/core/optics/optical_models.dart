import 'dart:math' as math;
import 'spectral_color.dart';

enum OpticType {
  emitter,
  mirror,
  prism,
  splitter,
  filter,
  crystal,
  occluder,
}

/// Immutable optical bench instrument placed in normalized bench coordinates
/// (x in [0, cols - 1], y in [0, rows - 1]).
class OpticPiece {
  const OpticPiece({
    required this.id,
    required this.type,
    required this.x,
    required this.y,
    this.angleDeg = 0.0,
    this.color = SpectralColor.white,
    this.movable = true,
    this.rotatable = true,
  });

  final String id;
  final OpticType type;
  final double x;
  final double y;
  final double angleDeg;
  final SpectralColor color;
  final bool movable;
  final bool rotatable;

  bool get isInteractive => movable || rotatable;

  /// Canonical angle normalized into [0, 360).
  double get normalizedAngle => normalizeAngle(angleDeg);

  /// Angle snap increment in degrees for this instrument.
  double get snapStepDeg {
    switch (type) {
      case OpticType.mirror:
      case OpticType.splitter:
        return 22.5;
      case OpticType.prism:
      case OpticType.emitter:
        return 45.0;
      case OpticType.filter:
      case OpticType.crystal:
      case OpticType.occluder:
        return 45.0;
    }
  }

  OpticPiece copyWith({
    String? id,
    OpticType? type,
    double? x,
    double? y,
    double? angleDeg,
    SpectralColor? color,
    bool? movable,
    bool? rotatable,
  }) {
    return OpticPiece(
      id: id ?? this.id,
      type: type ?? this.type,
      x: x ?? this.x,
      y: y ?? this.y,
      angleDeg: angleDeg != null ? normalizeAngle(angleDeg) : this.angleDeg,
      color: color ?? this.color,
      movable: movable ?? this.movable,
      rotatable: rotatable ?? this.rotatable,
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'type': type.name,
        'x': x,
        'y': y,
        'angleDeg': normalizedAngle,
        'color': color.name,
        'movable': movable,
        'rotatable': rotatable,
      };

  static OpticPiece? fromJson(Map<String, dynamic> map) {
    final id = map['id'];
    final typeName = map['type'];
    final x = map['x'];
    final y = map['y'];
    if (id is! String || typeName is! String || x is! num || y is! num) {
      return null;
    }
    OpticType? parsedType;
    for (final t in OpticType.values) {
      if (t.name == typeName) {
        parsedType = t;
        break;
      }
    }
    if (parsedType == null) return null;
    final dx = x.toDouble();
    final dy = y.toDouble();
    if (!dx.isFinite || !dy.isFinite) return null;
    final angle = (map['angleDeg'] is num) ? (map['angleDeg'] as num).toDouble() : 0.0;
    return OpticPiece(
      id: id,
      type: parsedType,
      x: dx,
      y: dy,
      angleDeg: angle.isFinite ? normalizeAngle(angle) : 0.0,
      color: SpectralColor.fromJson(map['color'] as String?),
      movable: map['movable'] is bool ? map['movable'] as bool : true,
      rotatable: map['rotatable'] is bool ? map['rotatable'] as bool : true,
    );
  }
}

class RaySegment {
  const RaySegment({
    required this.x1,
    required this.y1,
    required this.x2,
    required this.y2,
    required this.color,
    this.intensity = 1.0,
    this.depth = 0,
  });

  final double x1;
  final double y1;
  final double x2;
  final double y2;
  final SpectralColor color;
  final double intensity;
  final int depth;

  double get length {
    final dx = x2 - x1;
    final dy = y2 - y1;
    return math.sqrt(dx * dx + dy * dy);
  }
}

enum SparkKind { reflection, refraction, split, absorb, crystalHit }

class SparkPoint {
  const SparkPoint({
    required this.x,
    required this.y,
    required this.color,
    required this.kind,
  });

  final double x;
  final double y;
  final SpectralColor color;
  final SparkKind kind;
}

class CrystalStatus {
  const CrystalStatus({
    required this.pieceId,
    required this.requiredColor,
    required this.receivedMask,
  });

  final String pieceId;
  final SpectralColor requiredColor;
  final int receivedMask;

  SpectralColor? get receivedColor => SpectralColor.fromMask(receivedMask);

  bool get isAwakened => receivedMask == requiredColor.mask;

  bool get isOverloaded =>
      receivedMask != 0 && (receivedMask & ~requiredColor.mask) != 0;

  bool get isPartiallyCharged =>
      receivedMask != 0 && !isAwakened && !isOverloaded;
}

class TraceResult {
  const TraceResult({
    required this.segments,
    required this.sparks,
    required this.crystals,
  });

  final List<RaySegment> segments;
  final List<SparkPoint> sparks;
  final Map<String, CrystalStatus> crystals;

  int get totalCrystals => crystals.length;
  int get awakenedCrystals =>
      crystals.values.where((c) => c.isAwakened).length;

  bool get isSolved =>
      crystals.isNotEmpty && awakenedCrystals == totalCrystals;
}

class PieceTarget {
  const PieceTarget({
    required this.id,
    required this.x,
    required this.y,
    required this.angleDeg,
  });

  final String id;
  final double x;
  final double y;
  final double angleDeg;
}

class PuzzleLevel {
  const PuzzleLevel({
    required this.id,
    required this.chapter,
    required this.chapterTitle,
    required this.numberInChapter,
    required this.title,
    required this.subtitle,
    required this.cols,
    required this.rows,
    required this.par,
    required this.pieces,
    required this.solution,
    this.isDaily = false,
  });

  final String id;
  final int chapter;
  final String chapterTitle;
  final int numberInChapter;
  final String title;
  final String subtitle;
  final int cols;
  final int rows;
  final int par;
  final List<OpticPiece> pieces;
  final List<PieceTarget> solution;
  final bool isDaily;

  String get romanChapter => switch (chapter) {
        1 => 'I',
        2 => 'II',
        3 => 'III',
        _ => 'D',
      };

  String get code => isDaily
      ? 'DAILY'
      : '$romanChapter · ${numberInChapter.toString().padLeft(2, '0')}';

  /// Returns a piece list configured to the verified solution state.
  List<OpticPiece> solvedPieces() {
    final map = {for (final s in solution) s.id: s};
    return pieces.map((p) {
      final target = map[p.id];
      if (target == null) return p;
      return p.copyWith(x: target.x, y: target.y, angleDeg: target.angleDeg);
    }).toList(growable: false);
  }
}

double normalizeAngle(double deg) {
  if (!deg.isFinite) return 0.0;
  var r = deg % 360.0;
  if (r < 0) r += 360.0;
  if ((r - 360.0).abs() < 1e-6 || r.abs() < 1e-6) return 0.0;
  return r;
}

double snapAngle(double deg, double step) {
  if (!deg.isFinite || step <= 0) return 0.0;
  final snapped = (deg / step).round() * step;
  return normalizeAngle(snapped);
}

/// Shortest angular difference in [0, 180] (or [0, 90] for 180-degree symmetric mirrors/splitters).
double angularDistance(double a, double b, {bool symmetric180 = false}) {
  final period = symmetric180 ? 180.0 : 360.0;
  var diff = ((a - b) % period + period) % period;
  if (diff > period / 2) diff = period - diff;
  return diff;
}
