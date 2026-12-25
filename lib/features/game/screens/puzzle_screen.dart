import 'package:flutter/material.dart';
import '../../../app/theme.dart';
import '../../../core/optics/campaign_levels.dart';
import '../../../core/optics/daily_generator.dart';
import '../../../core/optics/optical_models.dart';
import '../app_controller.dart';
import '../bench_controller.dart';
import '../widgets/atlas_sheet.dart';
import '../widgets/bench_hud.dart';
import '../widgets/optical_bench_view.dart';
import '../widgets/victory_overlay.dart';

/// Optical Bench Puzzle screen powering both the 24-level Campaign and
/// interactive 7-day Daily Refraction archive, with portrait & landscape layouts.
class PuzzleScreen extends StatefulWidget {
  const PuzzleScreen({
    super.key,
    required this.app,
    required this.initialLevel,
  });

  final AppController app;
  final PuzzleLevel initialLevel;

  @override
  State<PuzzleScreen> createState() => _PuzzleScreenState();
}

class _PuzzleScreenState extends State<PuzzleScreen> {
  late PuzzleLevel _level;
  late BenchController _bench;
  int? _solvedMoves;

  @override
  void initState() {
    super.initState();
    _level = widget.initialLevel;
    _bench = _createBench(_level);
  }

  BenchController _createBench(PuzzleLevel level) {
    return BenchController(
      cols: level.cols,
      rows: level.rows,
      initialPieces: level.pieces,
      app: widget.app,
      level: level,
      onSolved: (moves) {
        widget.app.recordLevelCompletion(level, moves);
        if (mounted) {
          setState(() => _solvedMoves = moves);
        }
      },
    );
  }

  void _loadLevel(PuzzleLevel next) {
    widget.app.cancelPendingAudio();
    final oldBench = _bench;
    final nextBench = _createBench(next);
    setState(() {
      _level = next;
      _solvedMoves = null;
      _bench = nextBench;
    });
    WidgetsBinding.instance.addPostFrameCallback((_) => oldBench.dispose());
  }

  PuzzleLevel? get _nextCampaignLevel {
    if (_level.isDaily) return null;
    final idx = CampaignLevels.verified.indexWhere((l) => l.id == _level.id);
    if (idx < 0 || idx + 1 >= CampaignLevels.verified.length) return null;
    return CampaignLevels.verified[idx + 1];
  }

  void _openAtlas() {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: LumenColors.surface,
      builder: (_) => AtlasSheet(
        app: widget.app,
        onSelectLevel: _loadLevel,
      ),
    );
  }

  void _selectDailyDate(DateTime date) {
    final daily = DailyGenerator.forDate(date);
    if (daily.id == _level.id) return;
    _loadLevel(daily);
  }

  @override
  void dispose() {
    widget.app.cancelPendingAudio();
    _bench.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: widget.app,
      builder: (context, _) {
        final prefs = widget.app.preferences;
        final next = _nextCampaignLevel;
        final activeDateKey =
            _level.isDaily ? _level.id.replaceFirst('daily_', '') : null;

        return PopScope(
          canPop: true,
          onPopInvokedWithResult: (didPop, _) {
            if (didPop) {
              widget.app.cancelPendingAudio();
            }
          },
          child: Scaffold(
            backgroundColor: LumenColors.obsidian,
            body: SafeArea(
              child: Stack(
                children: [
                  LayoutBuilder(
                    builder: (context, constraints) {
                      final isLandscape =
                          constraints.maxWidth > constraints.maxHeight;
                      if (isLandscape) {
                        return Row(
                          children: [
                            Expanded(
                              flex: 6,
                              child: OpticalBenchView(
                                controller: _bench,
                                showGlyphs: prefs.spectralGlyphs,
                                reducedMotion: prefs.reducedMotion,
                              ),
                            ),
                            Expanded(
                              flex: 5,
                              child: Column(
                                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                children: [
                                  BenchTopBar(
                                    level: _level,
                                    controller: _bench,
                                    onBack: () => Navigator.of(context).pop(),
                                    onOpenAtlas: _openAtlas,
                                  ),
                                  if (_level.isDaily)
                                    _DailyHistoryStrip(
                                      app: widget.app,
                                      activeDateKey: activeDateKey!,
                                      onSelectDate: _selectDailyDate,
                                    ),
                                  Expanded(
                                    child: Center(
                                      child: _LandscapeInstrumentConsole(
                                        controller: _bench,
                                      ),
                                    ),
                                  ),
                                  BenchBottomDock(controller: _bench),
                                ],
                              ),
                            ),
                          ],
                        );
                      }

                      return Column(
                        children: [
                          BenchTopBar(
                            level: _level,
                            controller: _bench,
                            onBack: () => Navigator.of(context).pop(),
                            onOpenAtlas: _openAtlas,
                          ),
                          if (_level.isDaily)
                            _DailyHistoryStrip(
                              app: widget.app,
                              activeDateKey: activeDateKey!,
                              onSelectDate: _selectDailyDate,
                            ),
                          Expanded(
                            child: OpticalBenchView(
                              controller: _bench,
                              showGlyphs: prefs.spectralGlyphs,
                              reducedMotion: prefs.reducedMotion,
                            ),
                          ),
                          BenchBottomDock(controller: _bench),
                        ],
                      );
                    },
                  ),
                  if (_solvedMoves != null)
                    VictoryOverlay(
                      level: _level,
                      moves: _solvedMoves!,
                      facets: widget.app.calculateFacets(_solvedMoves!, _level.par),
                      hasNextLevel: next != null,
                      onReplay: () {
                        setState(() => _solvedMoves = null);
                        _bench.reset();
                      },
                      onNext: () {
                        if (next != null) _loadLevel(next);
                      },
                      onSanctuary: () => Navigator.of(context).pop(),
                    ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}

class _LandscapeInstrumentConsole extends StatelessWidget {
  const _LandscapeInstrumentConsole({required this.controller});

  final BenchController controller;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: controller,
      builder: (context, _) {
        final sel = controller.selectedPiece;
        final angleText = sel == null
            ? '—'
            : (sel.normalizedAngle % 1 == 0
                ? '${sel.normalizedAngle.toInt()}°'
                : '${sel.normalizedAngle.toStringAsFixed(1)}°');
        final stepText = sel == null
            ? '—'
            : (sel.snapStepDeg % 1 == 0
                ? '${sel.snapStepDeg.toInt()}°'
                : '${sel.snapStepDeg.toStringAsFixed(1)}°');
        final modeLabel = sel == null
            ? 'STANDBY'
            : (sel.movable && sel.rotatable
                ? 'SLIDE & TURN'
                : (sel.rotatable ? 'ORBITAL TURN' : 'SLIDE POSITION'));

        return Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
          child: Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
            decoration: BoxDecoration(
              color: LumenColors.surface.withValues(alpha: 0.72),
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: LumenColors.borderSubtle),
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Container(
                      width: 7,
                      height: 7,
                      decoration: BoxDecoration(
                        color: sel != null ? LumenColors.cyan : LumenColors.inkMuted,
                        shape: BoxShape.circle,
                      ),
                    ),
                    const SizedBox(width: 8),
                    Text(
                      sel != null
                          ? 'ACTIVE · ${sel.type.name.toUpperCase()}'
                          : 'OPTICAL TELEMETRY',
                      style: const TextStyle(
                        fontFamily: 'LumenMono',
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                        letterSpacing: 1.4,
                        color: LumenColors.brass,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                if (sel != null)
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      _ConsoleStat(label: 'ANGLE', value: angleText),
                      _ConsoleStat(label: 'DETENT', value: stepText),
                      _ConsoleStat(label: 'AXIS', value: modeLabel),
                    ],
                  )
                else
                  const Text(
                    'Tap any brass mirror, prism, or splitter to aim via the Orbital Ring.',
                    style: TextStyle(
                      fontSize: 12,
                      color: LumenColors.inkSecondary,
                      height: 1.35,
                    ),
                  ),
              ],
            ),
          ),
        );
      },
    );
  }
}

class _ConsoleStat extends StatelessWidget {
  const _ConsoleStat({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          label,
          style: const TextStyle(
            fontFamily: 'LumenMono',
            fontSize: 10.5,
            color: LumenColors.inkMuted,
            letterSpacing: 0.9,
          ),
        ),
        const SizedBox(height: 2),
        Text(
          value,
          style: const TextStyle(
            fontFamily: 'LumenMono',
            fontSize: 12.5,
            fontWeight: FontWeight.w700,
            color: LumenColors.inkPrimary,
          ),
        ),
      ],
    );
  }
}

class _DailyHistoryStrip extends StatelessWidget {
  const _DailyHistoryStrip({
    required this.app,
    required this.activeDateKey,
    required this.onSelectDate,
  });

  final AppController app;
  final String activeDateKey;
  final void Function(DateTime date) onSelectDate;

  @override
  Widget build(BuildContext context) {
    final days = app.lastSevenDays;
    final streak = app.dailyStreak;
    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 2, 12, 2),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 0),
        decoration: BoxDecoration(
          color: LumenColors.surface.withValues(alpha: 0.85),
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: LumenColors.borderSubtle),
        ),
        child: Row(
          children: [
            const Icon(
              Icons.local_fire_department_rounded,
              size: 16,
              color: LumenColors.amber,
            ),
            const SizedBox(width: 4),
            Text(
              '$streak',
              style: const TextStyle(
                fontFamily: 'LumenMono',
                fontSize: 12,
                fontWeight: FontWeight.w700,
                color: LumenColors.amber,
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Row(
                children: days.map((d) {
                  final selected = d.key == activeDateKey;
                  return Expanded(
                    child: Semantics(
                      button: true,
                      selected: selected,
                      label:
                          'Daily puzzle ${d.key}, ${d.solved ? "solved" : "unsolved"}',
                      child: InkWell(
                        borderRadius: BorderRadius.circular(10),
                        onTap: () => onSelectDate(d.date),
                        child: Container(
                          height: 48,
                          alignment: Alignment.center,
                          padding: const EdgeInsets.symmetric(horizontal: 2),
                          child: Container(
                            height: 34,
                            alignment: Alignment.center,
                            padding: const EdgeInsets.symmetric(horizontal: 2),
                            decoration: BoxDecoration(
                              color: selected
                                  ? LumenColors.cyan.withValues(alpha: 0.22)
                                  : (d.solved
                                      ? LumenColors.emerald.withValues(alpha: 0.20)
                                      : LumenColors.obsidian),
                              borderRadius: BorderRadius.circular(9),
                              border: Border.all(
                                width: selected ? 1.5 : 1.0,
                                color: selected
                                    ? LumenColors.cyan
                                    : (d.solved
                                        ? LumenColors.emerald
                                        : LumenColors.borderSubtle),
                              ),
                            ),
                            child: FittedBox(
                              fit: BoxFit.scaleDown,
                              child: Text(
                                '${d.dayOfMonth}',
                                style: TextStyle(
                                  fontFamily: 'LumenMono',
                                  fontSize: 11,
                                  fontWeight: FontWeight.w700,
                                  color: selected
                                      ? LumenColors.inkPrimary
                                      : (d.solved
                                          ? LumenColors.emerald
                                          : LumenColors.inkSecondary),
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  );
                }).toList(),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
