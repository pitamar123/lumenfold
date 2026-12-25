import 'package:flutter/material.dart';
import '../../../app/theme.dart';
import '../../../core/optics/optical_models.dart';
import '../bench_controller.dart';
import 'quartz_facet_icon.dart';

/// Precision glassmorphic top telemetry bar for Campaign & Daily Refraction screens.
class BenchTopBar extends StatelessWidget {
  const BenchTopBar({
    super.key,
    required this.level,
    required this.controller,
    required this.onBack,
    required this.onOpenAtlas,
  });

  final PuzzleLevel level;
  final BenchController controller;
  final VoidCallback onBack;
  final VoidCallback onOpenAtlas;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: controller,
      builder: (context, _) {
        final trace = controller.trace;
        return Padding(
          padding: const EdgeInsets.fromLTRB(12, 6, 12, 4),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  _IconChromeButton(
                    icon: Icons.arrow_back_rounded,
                    tooltip: 'Back to Sanctuary',
                    onTap: onBack,
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          level.code,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontFamily: 'LumenMono',
                            fontSize: 11,
                            fontWeight: FontWeight.w700,
                            letterSpacing: 1.5,
                            color: LumenColors.brass,
                          ),
                        ),
                        Text(
                          level.title,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontFamily: 'LumenSans',
                            fontSize: 16,
                            fontWeight: FontWeight.w500,
                            color: LumenColors.inkPrimary,
                            letterSpacing: 0.4,
                          ),
                        ),
                      ],
                    ),
                  ),
                  if (!level.isDaily) ...[
                    const SizedBox(width: 8),
                    _IconChromeButton(
                      icon: Icons.grid_view_rounded,
                      tooltip: 'Open Level Atlas',
                      onTap: onOpenAtlas,
                    ),
                  ],
                ],
              ),
              const SizedBox(height: 6),
              Row(
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  Expanded(
                    child: Padding(
                      padding: const EdgeInsets.only(left: 4, right: 8),
                      child: Text(
                        level.subtitle,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 12.5,
                          height: 1.25,
                          color: LumenColors.inkSecondary,
                        ),
                      ),
                    ),
                  ),
                  _CrystalTelemetryPill(
                    awakened: trace.awakenedCrystals,
                    total: trace.totalCrystals,
                    solved: trace.isSolved,
                  ),
                  const SizedBox(width: 6),
                  _ParTelemetryPill(
                    moves: controller.moves,
                    par: level.par,
                  ),
                ],
              ),
            ],
          ),
        );
      },
    );
  }
}

/// Precision bottom tactile control dock with >=48dp touch targets and >=11sp labels.
class BenchBottomDock extends StatelessWidget {
  const BenchBottomDock({
    super.key,
    required this.controller,
  });

  final BenchController controller;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: controller,
      builder: (context, _) {
        final sel = controller.selectedPiece;
        final canRotate = sel != null &&
            sel.rotatable &&
            sel.type != OpticType.filter &&
            sel.type != OpticType.crystal &&
            sel.type != OpticType.occluder &&
            !controller.hasCompleted;
        final stepLabel = sel == null
            ? '22.5°'
            : (sel.snapStepDeg % 1 == 0
                ? '${sel.snapStepDeg.toInt()}°'
                : '${sel.snapStepDeg.toStringAsFixed(1)}°');

        return Padding(
          padding: const EdgeInsets.fromLTRB(12, 4, 12, 10),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 6),
            decoration: BoxDecoration(
              color: LumenColors.surface.withValues(alpha: 0.94),
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: LumenColors.borderSubtle),
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceEvenly,
              children: [
                _DockActionButton(
                  icon: Icons.rotate_left_rounded,
                  label: '-$stepLabel',
                  enabled: canRotate,
                  accent: LumenColors.cyan,
                  onTap: () => controller.nudgeSelectedAngle(-1),
                ),
                _DockActionButton(
                  icon: Icons.rotate_right_rounded,
                  label: '+$stepLabel',
                  enabled: canRotate,
                  accent: LumenColors.cyan,
                  onTap: () => controller.nudgeSelectedAngle(1),
                ),
                Container(width: 1, height: 28, color: LumenColors.borderSubtle),
                _DockActionButton(
                  icon: Icons.undo_rounded,
                  label: 'UNDO',
                  enabled: controller.canUndo && !controller.hasCompleted,
                  accent: LumenColors.inkPrimary,
                  onTap: controller.undo,
                ),
                _DockActionButton(
                  icon: Icons.auto_awesome_outlined,
                  label: 'HINT',
                  enabled: !controller.hasCompleted,
                  accent: LumenColors.brass,
                  onTap: controller.showHint,
                ),
                _DockActionButton(
                  icon: Icons.refresh_rounded,
                  label: 'RESET',
                  enabled: controller.isModified || controller.activeHint != null,
                  accent: LumenColors.inkSecondary,
                  onTap: controller.reset,
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}

class _CrystalTelemetryPill extends StatelessWidget {
  const _CrystalTelemetryPill({
    required this.awakened,
    required this.total,
    required this.solved,
  });

  final int awakened;
  final int total;
  final bool solved;

  @override
  Widget build(BuildContext context) {
    final highlight = solved ? LumenColors.emerald : LumenColors.cyan;
    return Semantics(
      label: '$awakened of $total crystals awakened',
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
        decoration: BoxDecoration(
          color: LumenColors.surface,
          borderRadius: BorderRadius.circular(11),
          border: Border.all(color: highlight.withValues(alpha: 0.45)),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            QuartzFacetIcon(size: 13, lit: awakened > 0, color: highlight),
            const SizedBox(width: 5),
            Text(
              '$awakened/$total',
              style: const TextStyle(
                fontFamily: 'LumenMono',
                fontSize: 11.5,
                fontWeight: FontWeight.w700,
                color: LumenColors.inkPrimary,
                fontFeatures: [FontFeature.tabularFigures()],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _ParTelemetryPill extends StatelessWidget {
  const _ParTelemetryPill({
    required this.moves,
    required this.par,
  });

  final int moves;
  final int par;

  @override
  Widget build(BuildContext context) {
    final highlight = moves <= par ? LumenColors.brass : LumenColors.inkSecondary;
    return Semantics(
      label: '$moves moves, par $par',
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
        decoration: BoxDecoration(
          color: LumenColors.surface,
          borderRadius: BorderRadius.circular(11),
          border: Border.all(color: highlight.withValues(alpha: 0.45)),
        ),
        child: Text(
          'PAR $moves/$par',
          style: const TextStyle(
            fontFamily: 'LumenMono',
            fontSize: 11,
            fontWeight: FontWeight.w700,
            color: LumenColors.inkPrimary,
            fontFeatures: [FontFeature.tabularFigures()],
          ),
        ),
      ),
    );
  }
}

class _IconChromeButton extends StatelessWidget {
  const _IconChromeButton({
    required this.icon,
    required this.tooltip,
    required this.onTap,
  });

  final IconData icon;
  final String tooltip;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: tooltip,
      child: Semantics(
        button: true,
        label: tooltip,
        child: Material(
          color: LumenColors.surface,
          borderRadius: BorderRadius.circular(14),
          child: InkWell(
            onTap: onTap,
            borderRadius: BorderRadius.circular(14),
            child: Container(
              width: 48,
              height: 48,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: LumenColors.borderSubtle),
              ),
              child: Icon(icon, size: 21, color: LumenColors.inkPrimary),
            ),
          ),
        ),
      ),
    );
  }
}

class _DockActionButton extends StatelessWidget {
  const _DockActionButton({
    required this.icon,
    required this.label,
    required this.enabled,
    required this.accent,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final bool enabled;
  final Color accent;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final fg = enabled ? accent : LumenColors.inkMuted.withValues(alpha: 0.65);
    return Expanded(
      child: Semantics(
        button: true,
        enabled: enabled,
        label: label,
        child: InkWell(
          onTap: enabled ? onTap : null,
          borderRadius: BorderRadius.circular(12),
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 48, minWidth: 48),
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 4, horizontal: 2),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(icon, size: 20, color: fg),
                  const SizedBox(height: 2),
                  FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(
                      label,
                      maxLines: 1,
                      style: TextStyle(
                        fontFamily: 'LumenMono',
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                        letterSpacing: 0.4,
                        color: fg,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
