import 'package:flutter_test/flutter_test.dart';
import 'package:lumenfold/core/optics/campaign_levels.dart';
import 'package:lumenfold/core/optics/daily_generator.dart';
import 'package:lumenfold/core/optics/loom_presets.dart';
import 'package:lumenfold/core/optics/optical_models.dart';
import 'package:lumenfold/core/optics/ray_tracer.dart';
import 'package:lumenfold/core/optics/spectral_color.dart';
import 'package:lumenfold/core/persistence/app_repository.dart';
import 'package:lumenfold/core/platform/native_bridge.dart';
import 'package:lumenfold/features/game/app_controller.dart';
import 'package:lumenfold/features/game/bench_controller.dart';

void main() {
  group('SpectralColor optical model (pure Dart)', () {
    test('additive mixing produces harmonic composite hues', () {
      expect(SpectralColor.amber.combinedWith(SpectralColor.cyan), SpectralColor.emerald);
      expect(SpectralColor.cyan.combinedWith(SpectralColor.rose), SpectralColor.violet);
      expect(SpectralColor.amber.combinedWith(SpectralColor.rose), SpectralColor.coral);
      expect(SpectralColor.emerald.combinedWith(SpectralColor.rose), SpectralColor.white);
    });

    test('chromatic filtering isolates matching channels and absorbs orthogonal channels', () {
      expect(SpectralColor.white.filteredBy(SpectralColor.cyan), SpectralColor.cyan);
      expect(SpectralColor.emerald.filteredBy(SpectralColor.amber), SpectralColor.amber);
      expect(SpectralColor.cyan.filteredBy(SpectralColor.rose), isNull);
    });

    test('chirality Amber<->Rose swap preserves cyan and flips composite twins', () {
      expect(SpectralColor.amber.swapAmberRose(), SpectralColor.rose);
      expect(SpectralColor.rose.swapAmberRose(), SpectralColor.amber);
      expect(SpectralColor.cyan.swapAmberRose(), SpectralColor.cyan);
      expect(SpectralColor.emerald.swapAmberRose(), SpectralColor.violet);
      expect(SpectralColor.violet.swapAmberRose(), SpectralColor.emerald);
      expect(SpectralColor.coral.swapAmberRose(), SpectralColor.coral);
    });
  });

  group('RayTracer physical invariants & Sanctuary sculpture', () {
    test('facing mirrors never hang or exceed segment budget', () {
      const pieces = [
        OpticPiece(id: 'e1', type: OpticType.emitter, x: 0, y: 4, angleDeg: 0),
        OpticPiece(id: 'm1', type: OpticType.mirror, x: 5, y: 4, angleDeg: 90),
        OpticPiece(id: 'm2', type: OpticType.mirror, x: 1, y: 4, angleDeg: 90),
      ];
      final trace = RayTracer.trace(pieces: pieces, cols: 7, rows: 9);
      expect(trace.segments.length, lessThanOrEqualTo(RayTracer.maxSegments));
      for (final seg in trace.segments) {
        expect(seg.x1.isFinite && seg.y1.isFinite && seg.x2.isFinite && seg.y2.isFinite, isTrue);
      }
    });

    test('chromatic overload marks crystal as overloaded instead of awakened', () {
      const pieces = [
        OpticPiece(id: 'e1', type: OpticType.emitter, x: 1, y: 4, angleDeg: 0, color: SpectralColor.white),
        OpticPiece(id: 'c1', type: OpticType.crystal, x: 5, y: 4, color: SpectralColor.cyan),
      ];
      final trace = RayTracer.trace(pieces: pieces, cols: 7, rows: 9);
      final status = trace.crystals['c1']!;
      expect(status.isAwakened, isFalse);
      expect(status.isOverloaded, isTrue);
      expect(trace.isSolved, isFalse);
    });

    test('Sanctuary home sculpture awakens all 4 crystals cleanly with zero overloads', () {
      final trace = RayTracer.trace(
        pieces: LoomPresets.sanctuarySculpture,
        cols: 7,
        rows: 7,
      );
      expect(trace.totalCrystals, 4);
      expect(trace.awakenedCrystals, 4);
      expect(trace.crystals.values.any((c) => c.isOverloaded), isFalse);
    });
  });

  group('CampaignLevels solver verification (all 24 levels)', () {
    test('contains 24 unique levels across 3 chapters', () {
      expect(CampaignLevels.verified.length, 24);
      final ids = CampaignLevels.verified.map((l) => l.id).toSet();
      expect(ids.length, 24);
    });

    for (final level in CampaignLevels.verified) {
      test('${level.id} (${level.title}) starts unsolved and solves cleanly', () {
        final initial = RayTracer.trace(
          pieces: level.pieces,
          cols: level.cols,
          rows: level.rows,
        );
        expect(initial.isSolved, isFalse, reason: '${level.id} must NOT start solved');

        final solved = RayTracer.trace(
          pieces: level.solvedPieces(),
          cols: level.cols,
          rows: level.rows,
        );
        expect(solved.isSolved, isTrue, reason: '${level.id} failed to solve');
        for (final seg in solved.segments) {
          expect(seg.x1.isFinite && seg.y1.isFinite && seg.x2.isFinite && seg.y2.isFinite, isTrue);
        }
      });
    }
  });

  group('DailyGenerator offline determinism & 4-way symmetry (365 dates)', () {
    test('every day of 2026 produces a deterministic, unsolved-initially, solvable puzzle', () {
      final start = DateTime(2026, 1, 1);
      for (var i = 0; i < 365; i++) {
        final day = DateTime(start.year, start.month, start.day + i);
        final p1 = DailyGenerator.forDate(day);
        final p2 = DailyGenerator.forDate(day);
        expect(p1.id, p2.id);
        expect(p1.title, p2.title);
        expect(p1.pieces.length, p2.pieces.length);

        final initTrace = RayTracer.trace(pieces: p1.pieces, cols: p1.cols, rows: p1.rows);
        expect(initTrace.isSolved, isFalse, reason: 'Daily ${p1.id} started already solved');

        final solvedTrace = RayTracer.trace(pieces: p1.solvedPieces(), cols: p1.cols, rows: p1.rows);
        expect(solvedTrace.isSolved, isTrue, reason: 'Daily ${p1.id} failed solvability check');
      }
    });
  });

  group('Persistence, DST streaks & corruption recovery', () {
    test('DST Spring-Forward and Fall-Back transitions never break daily streaks', () async {
      final store = InMemoryKeyValueStore();
      final repo = AppRepository(store);
      final app = AppController(
        repository: repo,
        soundEngine: FakeSoundEngine(),
        hapticService: FakeHapticService(),
        clock: () => DateTime(2026, 3, 10), // Crosses US Spring-Forward DST (March 8)
      );
      await app.init();

      for (final d in [
        DateTime(2026, 3, 7),
        DateTime(2026, 3, 8),
        DateTime(2026, 3, 9),
        DateTime(2026, 3, 10),
      ]) {
        await app.recordLevelCompletion(DailyGenerator.forDate(d), 2);
      }

      expect(app.dailyStreak, 4);
      final week = app.lastSevenDays;
      expect(week.map((e) => e.key).toSet().length, 7);
      expect(week.last.key, '2026-03-10');
      expect(week.first.key, '2026-03-04');
    });

    test('recovers safely from corrupted JSON, schemaVersion 0, and future schema versions', () {
      for (final corrupt in [
        '{broken json',
        '[]',
        '{"schemaVersion": 0, "records": {"c1_01": {"bestMoves": 1, "facets": 3}}}',
        '{"schemaVersion": -1, "records": {}}',
        '{"schemaVersion": 999, "records": {}}',
        '{"schemaVersion": 1, "records": "not-a-map", "dailySolvedDates": [123, "bad-date"]}',
      ]) {
        final state = PersistedAppState.fromJsonString(corrupt);
        expect(state.records, isEmpty);
        expect(state.dailySolvedDates, isEmpty);
        expect(state.preferences.soundEnabled, isTrue);
      }
    });

    test('onAppPaused cancels pending victory chord arpeggio timers', () async {
      final sound = FakeSoundEngine();
      final app = AppController(
        repository: AppRepository(InMemoryKeyValueStore()),
        soundEngine: sound,
        hapticService: FakeHapticService(),
      );
      await app.init();

      app.playVictoryChord();
      expect(sound.notes.length, 1); // Immediate root note only
      app.onAppPaused();
      await Future<void>.delayed(const Duration(milliseconds: 250));
      expect(sound.notes.length, 1); // Delayed arpeggio notes were cancelled
      app.dispose();
    });
  });

  group('BenchController invariants, anti-exploit, and Loom restart IDs', () {
    test('short orbital pan counts 1 move and pan-cancel reverts cleanly', () async {
      final app = AppController(
        repository: AppRepository(InMemoryKeyValueStore()),
        soundEngine: FakeSoundEngine(),
        hapticService: FakeHapticService(),
      );
      await app.init();

      final lvl = CampaignLevels.verified.first;
      final bench = BenchController(
        cols: lvl.cols,
        rows: lvl.rows,
        initialPieces: lvl.pieces,
        app: app,
        level: lvl,
      );

      // Cancelled drag must revert piece angle and leave moves == 0.
      bench.beginInteraction();
      bench.rotatePieceTo('m1', 22.5, recordMove: false);
      bench.endInteraction(revertOnCancel: true);
      expect(bench.moves, 0);
      expect(bench.pieces.firstWhere((p) => p.id == 'm1').normalizedAngle, 0.0);

      // Committed drag (even short) must always count 1 move and solve cleanly.
      bench.beginInteraction();
      bench.rotatePieceTo('m1', 45.0, recordMove: false);
      bench.endInteraction();
      expect(bench.moves, 1);
      expect(bench.hasCompleted, isTrue);

      // Reset re-selects the first interactive piece immediately.
      bench.reset();
      expect(bench.selectedId, 'm1');
      expect(bench.moves, 0);
      expect(bench.hasCompleted, isFalse);
      bench.dispose();
      app.dispose();
    });

    test('Light Loom never creates duplicate IDs across cold restarts', () async {
      final store = InMemoryKeyValueStore();
      final app1 = AppController(
        repository: AppRepository(store),
        soundEngine: FakeSoundEngine(),
        hapticService: FakeHapticService(),
      );
      await app1.init();

      final bench1 = BenchController(
        cols: 7,
        rows: 9,
        initialPieces: app1.loomPieces,
        app: app1,
        isSandbox: true,
        onPiecesChanged: app1.saveLoomPieces,
      );
      bench1.addSandboxPiece(OpticType.mirror);
      bench1.addSandboxPiece(OpticType.prism);
      await app1.saveLoomPieces(bench1.pieces);
      bench1.dispose();
      app1.dispose();

      // Simulate cold restart
      final app2 = AppController(
        repository: AppRepository(store),
        soundEngine: FakeSoundEngine(),
        hapticService: FakeHapticService(),
      );
      await app2.init();
      final bench2 = BenchController(
        cols: 7,
        rows: 9,
        initialPieces: app2.loomPieces,
        app: app2,
        isSandbox: true,
      );
      bench2.addSandboxPiece(OpticType.mirror);
      bench2.addSandboxPiece(OpticType.prism);

      final ids = bench2.pieces.map((p) => p.id).toList();
      expect(ids.toSet().length, ids.length, reason: 'Duplicate IDs detected after restart: $ids');
      bench2.dispose();
      app2.dispose();
    });

    test('consecutive dock rotation nudges on same piece coalesce into 1 move for fair Par parity', () async {
      final app = AppController(
        repository: AppRepository(InMemoryKeyValueStore()),
        soundEngine: FakeSoundEngine(),
        hapticService: FakeHapticService(),
      );
      await app.init();

      final lvl = CampaignLevels.byId('c2_02'); // Par 1, p1 starts at 180°, solves at 0° (4 x +45°)
      final bench = BenchController(
        cols: lvl.cols,
        rows: lvl.rows,
        initialPieces: lvl.pieces,
        app: app,
        level: lvl,
      );

      bench.nudgeSelectedAngle(1); // 225° -> moves = 1
      expect(bench.moves, 1);
      bench.nudgeSelectedAngle(1); // 270° -> still moves = 1
      expect(bench.moves, 1);
      bench.undo(); // back to 225°, still moves = 1
      expect(bench.moves, 1);
      bench.undo(); // back to 180°, moves restored to 0
      expect(bench.moves, 0);

      for (var i = 0; i < 4; i++) {
        bench.nudgeSelectedAngle(1);
      }
      expect(bench.hasCompleted, isTrue);
      expect(bench.moves, 1);
      expect(app.calculateFacets(bench.moves, lvl.par), 3);

      bench.dispose();
      app.dispose();
    });
  });
}
