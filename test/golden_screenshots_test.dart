import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lumenfold/app/lumenfold_app.dart';
import 'package:lumenfold/app/theme.dart';
import 'package:lumenfold/core/optics/campaign_levels.dart';
import 'package:lumenfold/core/optics/daily_generator.dart';
import 'package:lumenfold/core/persistence/app_repository.dart';
import 'package:lumenfold/core/platform/native_bridge.dart';
import 'package:lumenfold/features/game/app_controller.dart';
import 'package:lumenfold/features/game/bench_controller.dart';
import 'package:lumenfold/features/game/screens/loom_screen.dart';
import 'package:lumenfold/features/game/screens/puzzle_screen.dart';
import 'package:lumenfold/features/game/widgets/bench_hud.dart';
import 'package:lumenfold/features/game/widgets/optical_bench_view.dart';

bool _fontsLoaded = false;

Future<void> _loadRealFonts() async {
  if (_fontsLoaded) return;
  _fontsLoaded = true;

  Future<void> loadFont(String family, List<String> paths) async {
    final loader = FontLoader(family);
    for (final path in paths) {
      final file = File(path);
      if (file.existsSync()) {
        final bytes = await file.readAsBytes();
        loader.addFont(Future.value(ByteData.sublistView(bytes)));
      }
    }
    await loader.load();
  }

  await loadFont('LumenSans', [
    'assets/fonts/Roboto-Light.ttf',
    'assets/fonts/Roboto-Regular.ttf',
    'assets/fonts/Roboto-Medium.ttf',
    'assets/fonts/Roboto-Bold.ttf',
  ]);
  await loadFont('LumenMono', [
    'assets/fonts/LiberationMono-Regular.ttf',
    'assets/fonts/LiberationMono-Bold.ttf',
  ]);
  await loadFont('MaterialIcons', [
    '/opt/flutter/bin/cache/artifacts/material_fonts/MaterialIcons-Regular.otf',
  ]);
}

Future<AppController> _makeApp({bool glyphs = false}) async {
  final app = AppController(
    repository: AppRepository(InMemoryKeyValueStore()),
    soundEngine: FakeSoundEngine(),
    hapticService: FakeHapticService(),
    clock: () => DateTime(2026, 12, 24),
  );
  await app.init();
  await app.updatePreferences(
    app.preferences.copyWith(reducedMotion: true, spectralGlyphs: glyphs),
  );
  await app.recordLevelCompletion(CampaignLevels.verified[0], 1);
  await app.recordLevelCompletion(CampaignLevels.verified[1], 2);
  await app.recordLevelCompletion(CampaignLevels.verified[2], 3);
  await app.recordLevelCompletion(DailyGenerator.forDate(DateTime(2026, 12, 23)), 2);
  return app;
}

void main() {
  setUpAll(() async {
    await _loadRealFonts();
  });

  testWidgets('Golden: Sanctuary 412x915 standard phone', (tester) async {
    tester.view.physicalSize = const Size(412, 915);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });

    final app = await _makeApp();
    addTearDown(app.dispose);
    await tester.pumpWidget(LumenfoldApp(controller: app));
    await tester.pumpAndSettle();
    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('goldens/sanctuary_412x915.png'),
    );
  });

  testWidgets('Golden: Sanctuary 360x640 compact phone', (tester) async {
    tester.view.physicalSize = const Size(360, 640);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });

    final app = await _makeApp();
    addTearDown(app.dispose);
    await tester.pumpWidget(LumenfoldApp(controller: app));
    await tester.pumpAndSettle();
    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('goldens/sanctuary_360x640.png'),
    );
  });

  testWidgets('Golden: Campaign Ch.2 Prism Puzzle with Orbital Ring', (tester) async {
    tester.view.physicalSize = const Size(412, 915);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });

    final app = await _makeApp();
    addTearDown(app.dispose);
    final level = CampaignLevels.byId('c2_03');
    await tester.pumpWidget(
      MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: LumenTheme.build(),
        home: PuzzleScreen(app: app, initialLevel: level),
      ),
    );
    await tester.pumpAndSettle();
    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('goldens/puzzle_c2_prism_orbital.png'),
    );
  });

  testWidgets('Golden: Campaign Ch.3 Grand Cathedral Solved', (tester) async {
    tester.view.physicalSize = const Size(412, 915);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });

    final app = await _makeApp(glyphs: true);
    addTearDown(app.dispose);
    final level = CampaignLevels.byId('c3_08');
    final bench = BenchController(
      cols: level.cols,
      rows: level.rows,
      initialPieces: level.pieces,
      app: app,
      level: level,
    );
    // Solve through real moves so HUD telemetry reads PAR 5/5!
    for (final target in level.solution) {
      bench.rotatePieceTo(target.id, target.angleDeg, recordMove: true);
    }
    bench.selectPiece(null);
    addTearDown(bench.dispose);

    await tester.pumpWidget(
      MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: LumenTheme.build(),
        home: Scaffold(
          backgroundColor: LumenColors.obsidian,
          body: SafeArea(
            child: Column(
              children: [
                BenchTopBar(level: level, controller: bench, onBack: () {}, onOpenAtlas: () {}),
                Expanded(
                  child: OpticalBenchView(
                    controller: bench,
                    showGlyphs: true,
                    reducedMotion: true,
                  ),
                ),
                BenchBottomDock(controller: bench),
              ],
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.pump(const Duration(milliseconds: 300));
    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('goldens/puzzle_c3_cathedral_solved.png'),
    );
  });

  testWidgets('Golden: Victory Overlay 3-Facet Mastery (real solve)', (tester) async {
    tester.view.physicalSize = const Size(412, 915);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });

    final app = await _makeApp();
    addTearDown(app.dispose);
    final level = CampaignLevels.byId('c2_02');
    await tester.pumpWidget(
      MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: LumenTheme.build(),
        home: PuzzleScreen(app: app, initialLevel: level),
      ),
    );
    await tester.pumpAndSettle();
    // Solve First Spectrum (p1@180° -> 0° via 4 taps or direct 180° -> solve in real PuzzleScreen!)
    for (var i = 0; i < 4; i++) {
      await tester.tap(find.text('+45°'));
      await tester.pump();
    }
    await tester.pumpAndSettle();
    await tester.pump(const Duration(milliseconds: 300));

    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('goldens/victory_overlay.png'),
    );
  });

  testWidgets('Golden: Daily Refraction with interactive 7-day strip', (tester) async {
    tester.view.physicalSize = const Size(412, 915);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });

    final app = await _makeApp();
    addTearDown(app.dispose);
    final daily = DailyGenerator.forDate(DateTime(2026, 12, 24));
    await tester.pumpWidget(
      MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: LumenTheme.build(),
        home: PuzzleScreen(app: app, initialLevel: daily),
      ),
    );
    await tester.pumpAndSettle();
    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('goldens/daily_refraction.png'),
    );
  });

  testWidgets('Golden: Light Loom Studio Cathedral Preset', (tester) async {
    tester.view.physicalSize = const Size(412, 915);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });

    final app = await _makeApp();
    addTearDown(app.dispose);
    await tester.pumpWidget(
      MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: LumenTheme.build(),
        home: LoomScreen(app: app),
      ),
    );
    await tester.pumpAndSettle();
    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('goldens/light_loom_studio.png'),
    );
  });

  testWidgets('Golden: Optical Atlas Modal Sheet', (tester) async {
    tester.view.physicalSize = const Size(412, 915);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });

    final app = await _makeApp();
    addTearDown(app.dispose);
    await tester.pumpWidget(LumenfoldApp(controller: app));
    await tester.pumpAndSettle();
    await tester.tap(find.textContaining('ATLAS'));
    await tester.pumpAndSettle();
    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('goldens/atlas_sheet.png'),
    );
  });

  testWidgets('Golden: Compact 360x640 Puzzle Screen', (tester) async {
    tester.view.physicalSize = const Size(360, 640);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });

    final app = await _makeApp();
    addTearDown(app.dispose);
    await tester.pumpWidget(
      MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: LumenTheme.build(),
        home: PuzzleScreen(app: app, initialLevel: CampaignLevels.byId('c3_08')),
      ),
    );
    await tester.pumpAndSettle();
    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('goldens/puzzle_compact_360x640.png'),
    );
  });

  testWidgets('Golden: Landscape 800x412 Puzzle Screen', (tester) async {
    tester.view.physicalSize = const Size(800, 412);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });

    final app = await _makeApp();
    addTearDown(app.dispose);
    await tester.pumpWidget(
      MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: LumenTheme.build(),
        home: PuzzleScreen(app: app, initialLevel: CampaignLevels.byId('c2_03')),
      ),
    );
    await tester.pumpAndSettle();
    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('goldens/puzzle_landscape_800x412.png'),
    );
  });

  testWidgets('Golden: Settings & Accessibility Sheet', (tester) async {
    tester.view.physicalSize = const Size(412, 915);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });

    final app = await _makeApp();
    addTearDown(app.dispose);
    await tester.pumpWidget(LumenfoldApp(controller: app));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Settings & Accessibility'));
    await tester.pumpAndSettle();
    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('goldens/settings_sheet.png'),
    );
  });
}
