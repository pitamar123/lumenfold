import 'dart:math' as math;
import 'campaign_levels.dart';
import 'optical_models.dart';
import 'ray_tracer.dart';

/// Deterministic offline Daily Refraction puzzle generator seeded by YYYY-MM-DD.
/// Applies full 4-way geometric symmetry (swapping Amber <-> Rose chirality on
/// odd-axis reflections so prisms remain physically exact) and verifies every
/// generated puzzle with RayTracer.
class DailyGenerator {
  DailyGenerator._();

  static String dateKey(DateTime dt) {
    final y = dt.year.toString().padLeft(4, '0');
    final m = dt.month.toString().padLeft(2, '0');
    final d = dt.day.toString().padLeft(2, '0');
    return '$y-$m-$d';
  }

  static PuzzleLevel forDate(DateTime date) {
    final key = dateKey(date);
    final seed = _hashKey(key);
    final rng = math.Random(seed);

    final pool = CampaignLevels.verified.sublist(3);
    final base = pool[rng.nextInt(pool.length)];

    final flipX = rng.nextBool();
    final flipY = rng.nextBool();
    final hasPrism = base.pieces.any((p) => p.type == OpticType.prism);
    final swapChiralColors = hasPrism && (flipX != flipY);

    final transformedPieces = base.pieces.map((p) {
      return _transformPiece(
        p,
        base.cols,
        base.rows,
        flipX: flipX,
        flipY: flipY,
        swapChiralColors: swapChiralColors,
      );
    }).toList();

    final transformedSolution = base.solution.map((t) {
      final orig = base.pieces.firstWhere((p) => p.id == t.id);
      final solPiece = orig.copyWith(x: t.x, y: t.y, angleDeg: t.angleDeg);
      final mapped = _transformPiece(
        solPiece,
        base.cols,
        base.rows,
        flipX: flipX,
        flipY: flipY,
        swapChiralColors: swapChiralColors,
      );
      return PieceTarget(
        id: mapped.id,
        x: mapped.x,
        y: mapped.y,
        angleDeg: mapped.normalizedAngle,
      );
    }).toList();

    final solMap = {for (final s in transformedSolution) s.id: s};
    final scrambled = transformedPieces.map((p) {
      final sol = solMap[p.id];
      if (sol == null || !p.rotatable) return p;
      final step = p.snapStepDeg;
      final offsetSteps = 1 + rng.nextInt(3);
      final newAngle = normalizeAngle(sol.angleDeg + step * offsetSteps);
      return p.copyWith(angleDeg: newAngle);
    }).toList();

    final title = _dailyTitle(rng);
    final candidate = PuzzleLevel(
      id: 'daily_$key',
      chapter: 0,
      chapterTitle: 'Daily Refraction',
      numberInChapter: date.day,
      title: title,
      subtitle: 'Offline refraction seeded for $key.',
      cols: base.cols,
      rows: base.rows,
      par: base.par,
      pieces: scrambled,
      solution: transformedSolution,
      isDaily: true,
    );

    final initialTrace = RayTracer.trace(
      pieces: candidate.pieces,
      cols: candidate.cols,
      rows: candidate.rows,
    );
    final solvedTrace = RayTracer.trace(
      pieces: candidate.solvedPieces(),
      cols: candidate.cols,
      rows: candidate.rows,
    );

    if (!initialTrace.isSolved && solvedTrace.isSolved) {
      return candidate;
    }

    return PuzzleLevel(
      id: 'daily_$key',
      chapter: 0,
      chapterTitle: 'Daily Refraction',
      numberInChapter: date.day,
      title: title,
      subtitle: 'Offline refraction seeded for $key.',
      cols: base.cols,
      rows: base.rows,
      par: base.par,
      pieces: base.pieces,
      solution: base.solution,
      isDaily: true,
    );
  }

  static OpticPiece _transformPiece(
    OpticPiece p,
    int cols,
    int rows, {
    required bool flipX,
    required bool flipY,
    required bool swapChiralColors,
  }) {
    final nx = flipX ? (cols - 1) - p.x : p.x;
    final ny = flipY ? (rows - 1) - p.y : p.y;
    var angle = p.normalizedAngle;
    if (flipX) {
      angle = normalizeAngle(180.0 - angle);
    }
    if (flipY) {
      angle = normalizeAngle(360.0 - angle);
    }
    final nextColor =
        swapChiralColors ? p.color.swapAmberRose() : p.color;
    return p.copyWith(x: nx, y: ny, angleDeg: angle, color: nextColor);
  }

  static int _hashKey(String key) {
    var h = 2166136261;
    for (var i = 0; i < key.length; i++) {
      h ^= key.codeUnitAt(i);
      h = (h * 16777619) & 0x7FFFFFFF;
    }
    return h;
  }

  static String _dailyTitle(math.Random rng) {
    const prefixes = [
      'Solstice',
      'Obsidian',
      'Chromatic',
      'Meridian',
      'Luminous',
      'Astral',
      'Halcyon',
      'Quartz',
      'Vesper',
      'Zenith',
      'Prismatic',
      'Aurelia',
    ];
    const nouns = [
      'Refraction',
      'Fold',
      'Confluence',
      'Sanctuary',
      'Aperture',
      'Harmonic',
      'Caustic',
      'Lattice',
      'Lens',
      'Spectrum',
    ];
    return '${prefixes[rng.nextInt(prefixes.length)]} ${nouns[rng.nextInt(nouns.length)]}';
  }
}
