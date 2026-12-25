import 'package:flutter/material.dart';
import '../../../app/theme.dart';
import '../../../core/optics/campaign_levels.dart';
import '../../../core/optics/daily_generator.dart';
import '../../../core/optics/loom_presets.dart';
import '../../../core/optics/optical_models.dart';
import '../app_controller.dart';
import '../bench_controller.dart';
import '../widgets/atlas_sheet.dart';
import '../widgets/optical_bench_view.dart';
import '../widgets/quartz_facet_icon.dart';
import '../widgets/settings_sheet.dart';
import 'loom_screen.dart';
import 'puzzle_screen.dart';

/// Live Interactive Sanctuary Home Screen.
/// Renders a harmoniously awakened 4-crystal prism sculpture right behind the
/// editorial title; touching any prism, splitter, or mirror bends live light.
class SanctuaryScreen extends StatefulWidget {
  const SanctuaryScreen({super.key, required this.app});

  final AppController app;

  @override
  State<SanctuaryScreen> createState() => _SanctuaryScreenState();
}

class _SanctuaryScreenState extends State<SanctuaryScreen> {
  late final BenchController _sanctuaryBench;

  @override
  void initState() {
    super.initState();
    _sanctuaryBench = BenchController(
      cols: 7,
      rows: 7,
      initialPieces: LoomPresets.sanctuarySculpture,
      app: widget.app,
      isSandbox: false,
    );
  }

  @override
  void dispose() {
    _sanctuaryBench.dispose();
    super.dispose();
  }

  void _openPuzzle(PuzzleLevel level) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => PuzzleScreen(app: widget.app, initialLevel: level),
      ),
    );
  }

  void _openDaily() {
    final daily = DailyGenerator.forDate(widget.app.today);
    _openPuzzle(daily);
  }

  void _openLoom() {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => LoomScreen(app: widget.app),
      ),
    );
  }

  void _openAtlas() {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: LumenColors.surface,
      builder: (_) => AtlasSheet(
        app: widget.app,
        onSelectLevel: _openPuzzle,
      ),
    );
  }

  void _openSettings() {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: LumenColors.surface,
      builder: (_) => SettingsSheet(app: widget.app),
    );
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: widget.app,
      builder: (context, _) {
        final nextLevel = widget.app.nextCampaignLevel;
        final completed = widget.app.completedCampaignCount;
        final total = CampaignLevels.verified.length;
        final streak = widget.app.dailyStreak;
        final dailyDone = widget.app.isTodayDailySolved;
        final prefs = widget.app.preferences;

        return Scaffold(
          backgroundColor: LumenColors.obsidian,
          body: SafeArea(
            child: LayoutBuilder(
              builder: (context, constraints) {
                final isLandscape = constraints.maxWidth > constraints.maxHeight;
                if (isLandscape) {
                  return Row(
                    children: [
                      Expanded(
                        flex: 5,
                        child: Padding(
                          padding: const EdgeInsets.fromLTRB(12, 10, 6, 10),
                          child: Column(
                            children: [
                              Expanded(
                                child: _buildLiveCanvas(
                                  prefs.spectralGlyphs,
                                  prefs.reducedMotion,
                                ),
                              ),
                              const SizedBox(height: 6),
                              _buildInteractionHintPill(),
                            ],
                          ),
                        ),
                      ),
                      Expanded(
                        flex: 5,
                        child: SingleChildScrollView(
                          padding: const EdgeInsets.fromLTRB(10, 10, 18, 14),
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              _buildTopUtilityRow(completed, total),
                              const SizedBox(height: 14),
                              _buildEditorialHeader(),
                              const SizedBox(height: 18),
                              _buildGatewayDeck(
                                nextLevel: nextLevel,
                                completed: completed,
                                streak: streak,
                                dailyDone: dailyDone,
                              ),
                            ],
                          ),
                        ),
                      ),
                    ],
                  );
                }

                return Column(
                  children: [
                    Padding(
                      padding: const EdgeInsets.fromLTRB(16, 8, 16, 2),
                      child: _buildTopUtilityRow(completed, total),
                    ),
                    Padding(
                      padding: const EdgeInsets.fromLTRB(20, 4, 20, 6),
                      child: _buildEditorialHeader(),
                    ),
                    Expanded(
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 13),
                        child: _buildLiveCanvas(
                          prefs.spectralGlyphs,
                          prefs.reducedMotion,
                        ),
                      ),
                    ),
                    Padding(
                      padding: const EdgeInsets.fromLTRB(16, 6, 16, 8),
                      child: _buildInteractionHintPill(),
                    ),
                    Padding(
                      padding: const EdgeInsets.fromLTRB(16, 0, 16, 14),
                      child: _buildGatewayDeck(
                        nextLevel: nextLevel,
                        completed: completed,
                        streak: streak,
                        dailyDone: dailyDone,
                      ),
                    ),
                  ],
                );
              },
            ),
          ),
        );
      },
    );
  }

  Widget _buildTopUtilityRow(int completed, int total) {
    return Row(
      children: [
        _HeaderChipButton(
          icon: Icons.grid_view_rounded,
          label: 'ATLAS $completed/$total',
          accent: LumenColors.brass,
          onTap: _openAtlas,
        ),
        const Spacer(),
        Tooltip(
          message: 'Settings & Accessibility',
          child: Semantics(
            button: true,
            label: 'Settings',
            child: Material(
              color: LumenColors.surface,
              borderRadius: BorderRadius.circular(14),
              child: InkWell(
                onTap: _openSettings,
                borderRadius: BorderRadius.circular(14),
                child: Container(
                  width: 48,
                  height: 48,
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: LumenColors.borderSubtle),
                  ),
                  child: const Icon(
                    Icons.tune_rounded,
                    size: 20,
                    color: LumenColors.inkPrimary,
                  ),
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildEditorialHeader() {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        FittedBox(
          fit: BoxFit.scaleDown,
          child: Text(
            'LUMENFOLD',
            style: Theme.of(context).textTheme.displaySmall?.copyWith(
                  fontWeight: FontWeight.w300,
                  letterSpacing: 8.0,
                ),
          ),
        ),
        const SizedBox(height: 4),
        const Text(
          'Bend light. Awaken glass.',
          textAlign: TextAlign.center,
          style: TextStyle(
            fontFamily: 'LumenSans',
            fontSize: 13,
            letterSpacing: 1.4,
            color: LumenColors.inkSecondary,
          ),
        ),
        const SizedBox(height: 10),
        // Signature 1px spectral prism dispersion hairline
        Container(
          width: 170,
          height: 1.2,
          decoration: const BoxDecoration(
            gradient: LinearGradient(
              colors: [
                Colors.transparent,
                LumenColors.amber,
                LumenColors.cyan,
                LumenColors.rose,
                Colors.transparent,
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildLiveCanvas(bool showGlyphs, bool reducedMotion) {
    return OpticalBenchView(
      controller: _sanctuaryBench,
      showGlyphs: showGlyphs,
      reducedMotion: reducedMotion,
      minimalChrome: true,
    );
  }

  Widget _buildInteractionHintPill() {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
      decoration: BoxDecoration(
        color: LumenColors.surface.withValues(alpha: 0.72),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: LumenColors.borderSubtle),
      ),
      child: const Text(
        'TOUCH PRISM OR MIRRORS TO BEND LIGHT',
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: TextStyle(
          fontFamily: 'LumenMono',
          fontSize: 11,
          letterSpacing: 0.9,
          color: LumenColors.inkSecondary,
        ),
      ),
    );
  }

  Widget _buildGatewayDeck({
    required PuzzleLevel nextLevel,
    required int completed,
    required int streak,
    required bool dailyDone,
  }) {
    final verb = completed == 0 ? 'BEGIN' : 'CONTINUE';

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        LuminousGlassButton(
          minHeight: 54,
          onPressed: () => _openPuzzle(nextLevel),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const Icon(Icons.play_arrow_rounded, size: 22),
              const SizedBox(width: 8),
              Flexible(
                child: Text(
                  verb,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontFamily: 'LumenSans',
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 2.0,
                    color: LumenColors.obsidian,
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: LumenColors.obsidian.withValues(alpha: 0.16),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Text(
                  nextLevel.code,
                  style: const TextStyle(
                    fontFamily: 'LumenMono',
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 1.0,
                    color: LumenColors.obsidian,
                  ),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 10),
        Row(
          children: [
            Expanded(
              child: _SecondaryGatewayCard(
                icon: dailyDone ? Icons.verified_rounded : Icons.wb_twilight_rounded,
                title: 'DAILY',
                subtitle: streak > 0
                    ? '$streak DAY STREAK'
                    : (dailyDone ? 'SOLVED TODAY' : 'TODAY\'S PRISM'),
                accent: dailyDone ? LumenColors.emerald : LumenColors.amber,
                onTap: _openDaily,
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: _SecondaryGatewayCard(
                icon: Icons.auto_fix_high_rounded,
                title: 'LIGHT LOOM',
                subtitle: 'OPEN STUDIO',
                accent: LumenColors.violet,
                onTap: _openLoom,
              ),
            ),
          ],
        ),
      ],
    );
  }
}

class _HeaderChipButton extends StatelessWidget {
  const _HeaderChipButton({
    required this.icon,
    required this.label,
    required this.accent,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final Color accent;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: label,
      child: Material(
        color: LumenColors.surface,
        borderRadius: BorderRadius.circular(14),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(14),
          child: Container(
            constraints: const BoxConstraints(minHeight: 48),
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: LumenColors.borderSubtle),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(icon, size: 17, color: accent),
                const SizedBox(width: 8),
                Text(
                  label,
                  style: const TextStyle(
                    fontFamily: 'LumenMono',
                    fontSize: 11.5,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 1.2,
                    color: LumenColors.inkPrimary,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _SecondaryGatewayCard extends StatelessWidget {
  const _SecondaryGatewayCard({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.accent,
    required this.onTap,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final Color accent;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: '$title, $subtitle',
      child: Material(
        color: LumenColors.surface,
        borderRadius: BorderRadius.circular(16),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(16),
          child: Container(
            constraints: const BoxConstraints(minHeight: 58),
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: accent.withValues(alpha: 0.36)),
            ),
            child: Row(
              children: [
                Icon(icon, size: 20, color: accent),
                const SizedBox(width: 8),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      FittedBox(
                        fit: BoxFit.scaleDown,
                        alignment: Alignment.centerLeft,
                        child: Text(
                          title,
                          maxLines: 1,
                          style: const TextStyle(
                            fontFamily: 'LumenMono',
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                            letterSpacing: 1.1,
                            color: LumenColors.inkPrimary,
                          ),
                        ),
                      ),
                      const SizedBox(height: 2),
                      FittedBox(
                        fit: BoxFit.scaleDown,
                        alignment: Alignment.centerLeft,
                        child: Text(
                          subtitle,
                          maxLines: 1,
                          style: TextStyle(
                            fontFamily: 'LumenMono',
                            fontSize: 11,
                            letterSpacing: 0.5,
                            color: accent,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
