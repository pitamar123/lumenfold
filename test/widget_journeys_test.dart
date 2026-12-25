import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lumenfold/app/lumenfold_app.dart';
import 'package:lumenfold/core/optics/campaign_levels.dart';
import 'package:lumenfold/core/persistence/app_repository.dart';
import 'package:lumenfold/core/platform/native_bridge.dart';
import 'package:lumenfold/features/game/app_controller.dart';
import 'package:lumenfold/features/game/canvas/bench_viewport.dart';
import 'package:lumenfold/features/game/screens/puzzle_screen.dart';
import 'package:lumenfold/features/game/widgets/optical_bench_view.dart';

Future<(AppController, FakeSoundEngine, FakeHapticService)> _buildTestApp() async {
  final sound = FakeSoundEngine();
  final haptics = FakeHapticService();
  final app = AppController(
    repository: AppRepository(InMemoryKeyValueStore()),
    soundEngine: sound,
    hapticService: haptics,
    clock: () => DateTime(2026, 12, 24),
  );
  await app.init();
  await app.updatePreferences(app.preferences.copyWith(reducedMotion: true));
  return (app, sound, haptics);
}

void main() {
  group('Real platform multi-viewport & 1.35x text-scale overflow verification', () {
    for (final viewport in [
      ('compact_360x640', const Size(360, 640), 1.0),
      ('standard_412x915', const Size(412, 915), 1.0),
      ('compact_360x640_scale_1.35x', const Size(360, 640), 1.35),
      ('landscape_800x412', const Size(800, 412), 1.0),
    ]) {
      testWidgets(
        'All screens + Atlas + Settings render with zero overflow on ${viewport.$1}',
        (tester) async {
          tester.view.physicalSize = viewport.$2;
          tester.view.devicePixelRatio = 1.0;
          tester.platformDispatcher.textScaleFactorTestValue = viewport.$3;
          addTearDown(() {
            tester.view.resetPhysicalSize();
            tester.view.resetDevicePixelRatio();
            tester.platformDispatcher.clearTextScaleFactorTestValue();
          });

          final (app, _, _) = await _buildTestApp();
          addTearDown(app.dispose);

          await tester.pumpWidget(LumenfoldApp(controller: app));
          await tester.pumpAndSettle();
          expect(find.text('LUMENFOLD'), findsOneWidget);
          expect(tester.takeException(), isNull);

          // Open Settings modal at this viewport & text scale
          await tester.tap(find.byTooltip('Settings & Accessibility'));
          await tester.pumpAndSettle();
          expect(find.text('OPTICAL INSTRUMENTS'), findsOneWidget);
          expect(tester.takeException(), isNull);
          await tester.tap(find.byTooltip('Close Settings'));
          await tester.pumpAndSettle();

          // Open Atlas modal at this viewport & text scale
          await tester.tap(find.textContaining('ATLAS'));
          await tester.pumpAndSettle();
          expect(find.text('OPTICAL ATLAS'), findsOneWidget);
          expect(tester.takeException(), isNull);
          await tester.tap(find.byTooltip('Close Atlas'));
          await tester.pumpAndSettle();

          // Navigate into Campaign
          await tester.tap(find.text('BEGIN'));
          await tester.pumpAndSettle();
          expect(find.text('Awakening'), findsOneWidget);
          expect(tester.takeException(), isNull);
          await tester.tap(find.byTooltip('Back to Sanctuary'));
          await tester.pumpAndSettle();

          // Navigate into Daily Refraction & verify 48dp touch target on archive day chip
          await tester.tap(find.text('DAILY'));
          await tester.pumpAndSettle();
          expect(find.text('DAILY'), findsOneWidget);
          expect(tester.takeException(), isNull);
          final day20InkWell = find.ancestor(
            of: find.text('20'),
            matching: find.byType(InkWell),
          );
          expect(tester.getSize(day20InkWell).height, greaterThanOrEqualTo(48.0));
          await tester.tap(day20InkWell);
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull);
          await tester.tap(find.byTooltip('Back to Sanctuary'));
          await tester.pumpAndSettle();

          // Navigate into Light Loom
          await tester.tap(find.text('LIGHT LOOM'));
          await tester.pumpAndSettle();
          expect(find.text('LIGHT LOOM'), findsOneWidget);
          expect(tester.takeException(), isNull);
        },
      );
    }
  });

  group('End-to-end gestures, rapid taps, semantics & lifecycle', () {
    testWidgets('Solving Level I-01 updates live Semantics, shows VictoryOverlay, and advances',
        (tester) async {
      tester.view.physicalSize = const Size(412, 915);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      final (app, sound, haptics) = await _buildTestApp();
      addTearDown(app.dispose);
      final semHandle = tester.ensureSemantics();

      await tester.pumpWidget(LumenfoldApp(controller: app));
      await tester.pumpAndSettle();

      await tester.tap(find.text('BEGIN'));
      await tester.pumpAndSettle();

      // Verify initial live Semantics label reports 0 of 1 crystals awakened
      expect(
        find.bySemanticsLabel(RegExp(r'Optical bench, 0 of 1 crystals awakened')),
        findsOneWidget,
      );

      // Rapid taps: Hint -> Rotate -> Undo -> Rotate x2 to solve
      await tester.tap(find.text('HINT'));
      await tester.pump();
      await tester.tap(find.text('+22.5°'));
      await tester.pump();
      await tester.tap(find.text('UNDO'));
      await tester.pump();
      await tester.tap(find.text('+22.5°'));
      await tester.pump();
      await tester.tap(find.text('+22.5°'));
      await tester.pumpAndSettle();
      await tester.pump(const Duration(milliseconds: 300));

      // Live Semantics dynamically updated to 1 of 1 crystals awakened!
      expect(
        find.bySemanticsLabel(RegExp(r'Optical bench, 1 of 1 crystals awakened')),
        findsOneWidget,
      );
      expect(find.text('NEXT LEVEL'), findsOneWidget);
      expect(app.completedCampaignCount, 1);
      expect(haptics.events, contains(HapticKind.victory));
      expect(sound.notes, isNotEmpty);

      // Advance to Level I-02 cleanly
      await tester.tap(find.text('NEXT LEVEL'));
      await tester.pumpAndSettle();
      expect(find.text('Twin Brass'), findsOneWidget);
      semHandle.dispose();
    });

    testWidgets('Adjacent optic tap is never hijacked by Orbital Protractor Ring',
        (tester) async {
      tester.view.physicalSize = const Size(412, 915);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      final (app, _, _) = await _buildTestApp();
      addTearDown(app.dispose);
      // Level c3_07 has prism at (2,4), splitter at (4,4), mirrors at (4,2) & (4,6)
      final lvl = CampaignLevels.byId('c3_07');

      await tester.pumpWidget(
        MaterialApp(
          home: PuzzleScreen(app: app, initialLevel: lvl),
        ),
      );
      await tester.pumpAndSettle();

      final benchRect = tester.getRect(find.byType(OpticalBenchView));
      final vp = BenchViewport.forBench(
        size: benchRect.size,
        cols: lvl.cols,
        rows: lvl.rows,
        minimalChrome: false,
      );

      // Tap splitter at (4,4) directly, then tap adjacent mirror at (4,2) — both must select cleanly!
      final s1Screen = benchRect.topLeft + vp.gridToScreen(4, 4);
      await tester.tapAt(s1Screen);
      await tester.pumpAndSettle();
      expect(
        find.bySemanticsLabel(RegExp(r'selected splitter')),
        findsOneWidget,
      );

      final m1Screen = benchRect.topLeft + vp.gridToScreen(4, 2);
      await tester.tapAt(m1Screen);
      await tester.pumpAndSettle();
      expect(
        find.bySemanticsLabel(RegExp(r'selected mirror')),
        findsOneWidget,
      );
    });

    testWidgets('Light Loom Undo, Clean View back handling, and AppLifecycle pause/resume',
        (tester) async {
      tester.view.physicalSize = const Size(412, 915);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      final (app, sound, _) = await _buildTestApp();
      addTearDown(app.dispose);
      await tester.pumpWidget(LumenfoldApp(controller: app));
      await tester.pumpAndSettle();

      await tester.tap(find.text('LIGHT LOOM'));
      await tester.pumpAndSettle();

      final beforeCount = app.loomPieces.length;
      await tester.tap(find.text('PRISM'));
      await tester.pumpAndSettle();
      expect(app.loomPieces.length, beforeCount + 1);

      // Undo in Light Loom restores previous piece count
      await tester.tap(find.byTooltip('Undo'));
      await tester.pumpAndSettle();
      expect(app.loomPieces.length, beforeCount);

      // Clean View toggle + exit
      await tester.tap(find.byTooltip('Clean Canvas View'));
      await tester.pumpAndSettle();
      expect(find.text('LIGHT LOOM'), findsNothing);
      await tester.tap(find.byTooltip('Show Studio Controls'));
      await tester.pumpAndSettle();
      expect(find.text('LIGHT LOOM'), findsOneWidget);

      // Lifecycle pause/resume dispatches to native sound engine
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
      expect(sound.pauseCount, greaterThanOrEqualTo(1));
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      expect(sound.resumeCount, greaterThanOrEqualTo(1));
    });
  });
}
