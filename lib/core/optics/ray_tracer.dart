import 'dart:collection';
import 'dart:math' as math;
import 'optical_models.dart';
import 'spectral_color.dart';

class _ActiveRay {
  const _ActiveRay({
    required this.ox,
    required this.oy,
    required this.dx,
    required this.dy,
    required this.color,
    required this.intensity,
    required this.depth,
    required this.ignoreId,
  });

  final double ox;
  final double oy;
  final double dx;
  final double dy;
  final SpectralColor color;
  final double intensity;
  final int depth;
  final String? ignoreId;
}

class _Hit {
  const _Hit({
    required this.t,
    required this.hx,
    required this.hy,
    required this.piece,
  });

  final double t;
  final double hx;
  final double hy;
  final OpticPiece piece;
}

/// Exact 2D analytical optical raycaster.
/// Supports emitters, beveled mirrors, dispersion prisms, dichroic beam splitters,
/// chromatic filters, translucent quartz receptor crystals, and basalt occluders.
class RayTracer {
  static const int maxDepth = 28;
  static const int maxSegments = 96;
  static const double _eps = 1e-4;
  static const double mirrorHalfLength = 0.43;
  static const double pieceRadius = 0.34;
  static const double occluderRadius = 0.38;

  static TraceResult trace({
    required List<OpticPiece> pieces,
    required int cols,
    required int rows,
  }) {
    final segments = <RaySegment>[];
    final sparks = <SparkPoint>[];
    final crystalMasks = <String, int>{};
    final crystalPieces = <String, OpticPiece>{};

    for (final p in pieces) {
      if (p.type == OpticType.crystal) {
        crystalMasks[p.id] = 0;
        crystalPieces[p.id] = p;
      }
    }

    final queue = Queue<_ActiveRay>();
    // Deduplicate identical (piece, direction-bucket, color) emissions to prevent infinite loops.
    final visitedStates = <String>{};

    for (final p in pieces) {
      if (p.type == OpticType.emitter) {
        final rad = p.normalizedAngle * math.pi / 180.0;
        final dx = math.cos(rad);
        final dy = math.sin(rad);
        queue.add(_ActiveRay(
          ox: p.x + dx * 0.28,
          oy: p.y + dy * 0.28,
          dx: dx,
          dy: dy,
          color: p.color,
          intensity: 1.0,
          depth: 0,
          ignoreId: p.id,
        ));
      }
    }

    const minX = -0.5;
    final maxX = cols - 0.5;
    const minY = -0.5;
    final maxY = rows - 0.5;

    while (queue.isNotEmpty && segments.length < maxSegments) {
      final ray = queue.removeFirst();
      if (ray.depth > maxDepth || ray.intensity < 0.12) continue;

      final boundT = _intersectBounds(
        ray.ox,
        ray.oy,
        ray.dx,
        ray.dy,
        minX,
        maxX,
        minY,
        maxY,
      );
      if (!boundT.isFinite || boundT <= _eps) continue;

      _Hit? nearest;
      for (final piece in pieces) {
        if (piece.id == ray.ignoreId) continue;
        final hit = _intersectPiece(ray, piece);
        if (hit != null && hit.t > _eps && hit.t < boundT) {
          if (nearest == null || hit.t < nearest.t) {
            nearest = hit;
          }
        }
      }

      if (nearest == null) {
        segments.add(RaySegment(
          x1: ray.ox,
          y1: ray.oy,
          x2: ray.ox + ray.dx * boundT,
          y2: ray.oy + ray.dy * boundT,
          color: ray.color,
          intensity: ray.intensity,
          depth: ray.depth,
        ));
        continue;
      }

      final piece = nearest.piece;
      // Snap ray termination cleanly to piece center for circular optics so rays align visually.
      final double endX;
      final double endY;
      if (piece.type == OpticType.mirror || piece.type == OpticType.splitter) {
        endX = nearest.hx;
        endY = nearest.hy;
      } else {
        endX = piece.x;
        endY = piece.y;
      }

      segments.add(RaySegment(
        x1: ray.ox,
        y1: ray.oy,
        x2: endX,
        y2: endY,
        color: ray.color,
        intensity: ray.intensity,
        depth: ray.depth,
      ));

      final dirBucket =
          ((normalizeAngle(math.atan2(ray.dy, ray.dx) * 180.0 / math.pi) / 5.0)
                  .round()) %
              72;
      final visitKey = '${piece.id}:$dirBucket:${ray.color.mask}';
      if (!visitedStates.add(visitKey)) {
        continue;
      }

      switch (piece.type) {
        case OpticType.emitter:
        case OpticType.occluder:
          sparks.add(SparkPoint(
            x: nearest.hx,
            y: nearest.hy,
            color: ray.color,
            kind: SparkKind.absorb,
          ));
          break;

        case OpticType.mirror:
          final reflected = _reflect(ray.dx, ray.dy, piece.normalizedAngle);
          if (reflected != null) {
            sparks.add(SparkPoint(
              x: endX,
              y: endY,
              color: ray.color,
              kind: SparkKind.reflection,
            ));
            queue.add(_ActiveRay(
              ox: endX,
              oy: endY,
              dx: reflected.$1,
              dy: reflected.$2,
              color: ray.color,
              intensity: ray.intensity * 0.96,
              depth: ray.depth + 1,
              ignoreId: piece.id,
            ));
          }
          break;

        case OpticType.splitter:
          sparks.add(SparkPoint(
            x: endX,
            y: endY,
            color: ray.color,
            kind: SparkKind.split,
          ));
          // Transmitted ray continues straight.
          queue.add(_ActiveRay(
            ox: endX,
            oy: endY,
            dx: ray.dx,
            dy: ray.dy,
            color: ray.color,
            intensity: (ray.intensity * 0.88).clamp(0.45, 1.0),
            depth: ray.depth + 1,
            ignoreId: piece.id,
          ));
          // Reflected ray bounces off the dichroic surface.
          final reflected = _reflect(ray.dx, ray.dy, piece.normalizedAngle);
          if (reflected != null) {
            queue.add(_ActiveRay(
              ox: endX,
              oy: endY,
              dx: reflected.$1,
              dy: reflected.$2,
              color: ray.color,
              intensity: (ray.intensity * 0.88).clamp(0.45, 1.0),
              depth: ray.depth + 1,
              ignoreId: piece.id,
            ));
          }
          break;

        case OpticType.prism:
          sparks.add(SparkPoint(
            x: piece.x,
            y: piece.y,
            color: ray.color,
            kind: SparkKind.refraction,
          ));
          // Prism disperses constituent primary colors symmetrically around its exit axis:
          // Amber -> angle - 45°, Cyan -> angle, Rose -> angle + 45°.
          final baseDeg = piece.normalizedAngle;
          void emitChannel(SpectralColor channel, double offsetDeg) {
            final rad = normalizeAngle(baseDeg + offsetDeg) * math.pi / 180.0;
            queue.add(_ActiveRay(
              ox: piece.x,
              oy: piece.y,
              dx: math.cos(rad),
              dy: math.sin(rad),
              color: channel,
              intensity: (ray.intensity * 0.94).clamp(0.55, 1.0),
              depth: ray.depth + 1,
              ignoreId: piece.id,
            ));
          }

          if (ray.color.hasAmber) emitChannel(SpectralColor.amber, -45.0);
          if (ray.color.hasCyan) emitChannel(SpectralColor.cyan, 0.0);
          if (ray.color.hasRose) emitChannel(SpectralColor.rose, 45.0);
          break;

        case OpticType.filter:
          final filtered = ray.color.filteredBy(piece.color);
          if (filtered != null) {
            sparks.add(SparkPoint(
              x: piece.x,
              y: piece.y,
              color: filtered,
              kind: SparkKind.refraction,
            ));
            queue.add(_ActiveRay(
              ox: piece.x,
              oy: piece.y,
              dx: ray.dx,
              dy: ray.dy,
              color: filtered,
              intensity: ray.intensity * 0.95,
              depth: ray.depth + 1,
              ignoreId: piece.id,
            ));
          } else {
            sparks.add(SparkPoint(
              x: piece.x,
              y: piece.y,
              color: piece.color,
              kind: SparkKind.absorb,
            ));
          }
          break;

        case OpticType.crystal:
          crystalMasks[piece.id] = (crystalMasks[piece.id] ?? 0) | ray.color.mask;
          sparks.add(SparkPoint(
            x: piece.x,
            y: piece.y,
            color: ray.color,
            kind: SparkKind.crystalHit,
          ));
          // Translucent quartz allows the ray to continue to downstream optics/crystals.
          queue.add(_ActiveRay(
            ox: piece.x,
            oy: piece.y,
            dx: ray.dx,
            dy: ray.dy,
            color: ray.color,
            intensity: ray.intensity * 0.92,
            depth: ray.depth + 1,
            ignoreId: piece.id,
          ));
          break;
      }
    }

    final crystals = <String, CrystalStatus>{};
    for (final entry in crystalPieces.entries) {
      crystals[entry.key] = CrystalStatus(
        pieceId: entry.key,
        requiredColor: entry.value.color,
        receivedMask: crystalMasks[entry.key] ?? 0,
      );
    }

    return TraceResult(
      segments: segments,
      sparks: sparks,
      crystals: crystals,
    );
  }

  static _Hit? _intersectPiece(_ActiveRay ray, OpticPiece piece) {
    if (piece.type == OpticType.mirror || piece.type == OpticType.splitter) {
      return _intersectSegment(ray, piece);
    }
    final radius = piece.type == OpticType.occluder
        ? occluderRadius
        : pieceRadius;
    return _intersectCircle(ray, piece, radius);
  }

  static _Hit? _intersectSegment(_ActiveRay ray, OpticPiece piece) {
    final rad = piece.normalizedAngle * math.pi / 180.0;
    final tx = math.cos(rad);
    final ty = math.sin(rad);

    // Solve o + t*d = p + u*segDir
    final denom = ray.dx * ty - ray.dy * tx;
    if (denom.abs() < 1e-5) return null;

    final px = piece.x - ray.ox;
    final py = piece.y - ray.oy;
    final t = (px * ty - py * tx) / denom;
    if (t <= _eps) return null;

    final u = (px * ray.dy - py * ray.dx) / denom;
    if (u.abs() > mirrorHalfLength) return null;

    // If the ray passes very close to the optic center (<= 0.12 cell), snap impact
    // to exact center so lattice-aligned puzzle bounces never drift over 6+ bounces.
    final snapCenter = u.abs() < 0.12;
    final hx = snapCenter ? piece.x : ray.ox + ray.dx * t;
    final hy = snapCenter ? piece.y : ray.oy + ray.dy * t;
    final finalT = snapCenter
        ? math.sqrt((hx - ray.ox) * (hx - ray.ox) + (hy - ray.oy) * (hy - ray.oy))
        : t;

    return _Hit(t: finalT, hx: hx, hy: hy, piece: piece);
  }

  static _Hit? _intersectCircle(_ActiveRay ray, OpticPiece piece, double r) {
    final fx = ray.ox - piece.x;
    final fy = ray.oy - piece.y;
    final b = 2.0 * (fx * ray.dx + fy * ray.dy);
    final c = fx * fx + fy * fy - r * r;
    final disc = b * b - 4.0 * c;
    if (disc < 0) return null;
    final sqrtDisc = math.sqrt(disc);
    final t1 = (-b - sqrtDisc) * 0.5;
    final t2 = (-b + sqrtDisc) * 0.5;
    final t = t1 > _eps ? t1 : (t2 > _eps ? t2 : -1.0);
    if (t <= _eps) return null;
    return _Hit(
      t: t,
      hx: ray.ox + ray.dx * t,
      hy: ray.oy + ray.dy * t,
      piece: piece,
    );
  }

  static (double, double)? _reflect(double dx, double dy, double angleDeg) {
    final rad = angleDeg * math.pi / 180.0;
    final nx = -math.sin(rad);
    final ny = math.cos(rad);
    final dot = dx * nx + dy * ny;
    if (dot.abs() < 1e-4) return null;
    var rx = dx - 2.0 * dot * nx;
    var ry = dy - 2.0 * dot * ny;
    final len = math.sqrt(rx * rx + ry * ry);
    if (len < 1e-6) return null;
    rx /= len;
    ry /= len;
    return (rx, ry);
  }

  static double _intersectBounds(
    double ox,
    double oy,
    double dx,
    double dy,
    double minX,
    double maxX,
    double minY,
    double maxY,
  ) {
    var best = double.infinity;
    if (dx.abs() > 1e-7) {
      final t1 = (minX - ox) / dx;
      final t2 = (maxX - ox) / dx;
      if (t1 > _eps && t1 < best) best = t1;
      if (t2 > _eps && t2 < best) best = t2;
    }
    if (dy.abs() > 1e-7) {
      final t3 = (minY - oy) / dy;
      final t4 = (maxY - oy) / dy;
      if (t3 > _eps && t3 < best) best = t3;
      if (t4 > _eps && t4 < best) best = t4;
    }
    return best;
  }
}
