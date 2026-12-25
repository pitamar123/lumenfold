import 'package:flutter/material.dart';
import '../../../app/theme.dart';
import '../../../core/optics/loom_presets.dart';
import '../../../core/optics/optical_models.dart';
import '../app_controller.dart';
import '../bench_controller.dart';
import '../widgets/optical_bench_view.dart';
import '../widgets/quartz_facet_icon.dart';

/// Freeform Optical Art Studio (Light Loom) with scoped rebuilds (zero full-screen
/// rebuild on drag), Undo button, 3 curated luminous presets, right-edge fade
/// instrument palette, landscape support, clean-view toggle, and offline auto-save.
class LoomScreen extends StatefulWidget {
  const LoomScreen({super.key, required this.app});

  final AppController app;

  @override
  State<LoomScreen> createState() => _LoomScreenState();
}

class _LoomScreenState extends State<LoomScreen> {
  late final BenchController _bench;
  bool _cleanView = false;

  @override
  void initState() {
    super.initState();
    _bench = BenchController(
      cols: 7,
      rows: 9,
      initialPieces: widget.app.loomPieces,
      app: widget.app,
      isSandbox: true,
      onPiecesChanged: (pieces) {
        widget.app.saveLoomPieces(pieces);
      },
    );
  }

  @override
  void dispose() {
    _bench.dispose();
    super.dispose();
  }

  void _spawnPiece(OpticType type) {
    final added = _bench.addSandboxPiece(type);
    if (!added && mounted) {
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          const SnackBar(
            backgroundColor: LumenColors.surfaceElevated,
            behavior: SnackBarBehavior.floating,
            duration: Duration(seconds: 2),
            content: Text(
              'Studio capacity reached (26 instruments). Remove one to add more.',
              style: TextStyle(color: LumenColors.inkPrimary, fontSize: 12.5),
            ),
          ),
        );
    }
  }

  void _openPresetsSheet() {
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: LumenColors.surface,
      builder: (ctx) => SafeArea(
        top: false,
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 22),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Center(
                child: Container(
                  width: 40,
                  height: 4,
                  decoration: BoxDecoration(
                    color: LumenColors.borderGlow,
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ),
              const SizedBox(height: 14),
              const Text(
                'OPTICAL SCULPTURE PRESETS',
                style: TextStyle(
                  fontFamily: 'LumenMono',
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                  letterSpacing: 1.8,
                  color: LumenColors.inkPrimary,
                ),
              ),
              const SizedBox(height: 12),
              ...LoomPresets.all.map((preset) {
                return Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: Material(
                    color: LumenColors.obsidian,
                    borderRadius: BorderRadius.circular(14),
                    child: InkWell(
                      borderRadius: BorderRadius.circular(14),
                      onTap: () {
                        Navigator.of(ctx).pop();
                        _bench.loadPresetPieces(preset.pieces);
                      },
                      child: Container(
                        constraints: const BoxConstraints(minHeight: 54),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 10,
                        ),
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(color: LumenColors.borderSubtle),
                        ),
                        child: Row(
                          children: [
                            const Icon(
                              Icons.auto_awesome_rounded,
                              size: 18,
                              color: LumenColors.violet,
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    preset.name,
                                    style: const TextStyle(
                                      fontSize: 14,
                                      fontWeight: FontWeight.w500,
                                      color: LumenColors.inkPrimary,
                                    ),
                                  ),
                                  Text(
                                    preset.tagline,
                                    style: const TextStyle(
                                      fontSize: 12,
                                      color: LumenColors.inkSecondary,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            const Icon(
                              Icons.chevron_right_rounded,
                              color: LumenColors.inkMuted,
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                );
              }),
              const SizedBox(height: 6),
              ConstrainedBox(
                constraints: const BoxConstraints(
                  minWidth: double.infinity,
                  minHeight: 48,
                ),
                child: OutlinedButton(
                  onPressed: () {
                    Navigator.of(ctx).pop();
                    _bench.clearSandbox();
                  },
                  style: OutlinedButton.styleFrom(
                    foregroundColor: LumenColors.inkSecondary,
                    side: const BorderSide(color: LumenColors.borderSubtle),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                  child: const Text(
                    'CLEAR TO SINGLE EMITTER',
                    style: TextStyle(
                      fontFamily: 'LumenMono',
                      fontSize: 11.5,
                      fontWeight: FontWeight.w700,
                      letterSpacing: 1.2,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    // Only listen to widget.app at screen level; _bench listeners are scoped tightly
    // to the Undo icon and Selected-Instrument bar so dragging never rebuilds the screen!
    return ListenableBuilder(
      listenable: widget.app,
      builder: (context, _) {
        final prefs = widget.app.preferences;

        return PopScope(
          canPop: !_cleanView,
          onPopInvokedWithResult: (didPop, _) {
            if (!didPop && _cleanView) {
              setState(() => _cleanView = false);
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
                      if (isLandscape && !_cleanView) {
                        return Row(
                          children: [
                            Expanded(
                              flex: 5,
                              child: OpticalBenchView(
                                controller: _bench,
                                showGlyphs: prefs.spectralGlyphs,
                                reducedMotion: prefs.reducedMotion,
                              ),
                            ),
                            Expanded(
                              flex: 5,
                              child: Column(
                                children: [
                                  _buildHeader(),
                                  const Spacer(),
                                  _buildSelectedInspector(),
                                  _buildInstrumentPalette(),
                                ],
                              ),
                            ),
                          ],
                        );
                      }

                      return Column(
                        children: [
                          if (!_cleanView) _buildHeader(),
                          Expanded(
                            child: OpticalBenchView(
                              controller: _bench,
                              showGlyphs: prefs.spectralGlyphs,
                              reducedMotion: prefs.reducedMotion,
                              minimalChrome: _cleanView,
                            ),
                          ),
                          if (!_cleanView) ...[
                            _buildSelectedInspector(),
                            _buildInstrumentPalette(),
                          ],
                        ],
                      );
                    },
                  ),
                  if (_cleanView)
                    Positioned(
                      top: 10,
                      right: 12,
                      child: _LoomTopButton(
                        icon: Icons.fullscreen_exit_rounded,
                        tooltip: 'Show Studio Controls',
                        onTap: () => setState(() => _cleanView = false),
                      ),
                    ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _buildHeader() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(10, 6, 10, 4),
      child: Row(
        children: [
          _LoomTopButton(
            icon: Icons.arrow_back_rounded,
            tooltip: 'Back to Sanctuary',
            onTap: () => Navigator.of(context).pop(),
          ),
          const SizedBox(width: 10),
          const Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'LIGHT LOOM',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontFamily: 'LumenMono',
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 1.8,
                    color: LumenColors.inkPrimary,
                  ),
                ),
                Text(
                  'Freeform optical studio',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 12,
                    color: LumenColors.inkSecondary,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          ListenableBuilder(
            listenable: _bench,
            builder: (context, _) {
              return _LoomTopButton(
                icon: Icons.undo_rounded,
                tooltip: 'Undo',
                accent: _bench.canUndo
                    ? LumenColors.inkPrimary
                    : LumenColors.inkMuted.withValues(alpha: 0.5),
                onTap: _bench.canUndo ? _bench.undo : null,
              );
            },
          ),
          const SizedBox(width: 6),
          _LoomTopButton(
            icon: Icons.auto_awesome_rounded,
            tooltip: 'Presets',
            accent: LumenColors.violet,
            onTap: _openPresetsSheet,
          ),
          const SizedBox(width: 6),
          _LoomTopButton(
            icon: Icons.fullscreen_rounded,
            tooltip: 'Clean Canvas View',
            onTap: () {
              _bench.selectPiece(null);
              setState(() => _cleanView = true);
            },
          ),
        ],
      ),
    );
  }

  Widget _buildSelectedInspector() {
    return ListenableBuilder(
      listenable: _bench,
      builder: (context, _) {
        final sel = _bench.selectedPiece;
        if (sel == null) return const SizedBox.shrink();
        final canColor = sel.type == OpticType.emitter ||
            sel.type == OpticType.filter ||
            sel.type == OpticType.crystal;
        final canRotate = sel.type != OpticType.filter &&
            sel.type != OpticType.crystal &&
            sel.type != OpticType.occluder;

        return Padding(
          padding: const EdgeInsets.fromLTRB(12, 2, 12, 4),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
            decoration: BoxDecoration(
              color: LumenColors.surfaceElevated,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: LumenColors.borderGlow),
            ),
            child: Row(
              children: [
                Text(
                  sel.type.name.toUpperCase(),
                  style: const TextStyle(
                    fontFamily: 'LumenMono',
                    fontSize: 11.5,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 1.2,
                    color: LumenColors.brass,
                  ),
                ),
                const Spacer(),
                if (canRotate) ...[
                  IconButton(
                    tooltip: 'Rotate Left',
                    onPressed: () => _bench.nudgeSelectedAngle(-1),
                    icon: const Icon(
                      Icons.rotate_left_rounded,
                      size: 20,
                      color: LumenColors.cyan,
                    ),
                  ),
                  IconButton(
                    tooltip: 'Rotate Right',
                    onPressed: () => _bench.nudgeSelectedAngle(1),
                    icon: const Icon(
                      Icons.rotate_right_rounded,
                      size: 20,
                      color: LumenColors.cyan,
                    ),
                  ),
                ],
                if (canColor)
                  IconButton(
                    tooltip: 'Cycle Spectral Color',
                    onPressed: _bench.cycleSelectedColor,
                    icon: Icon(
                      Icons.palette_outlined,
                      size: 20,
                      color: sel.color.color,
                    ),
                  ),
                IconButton(
                  tooltip: 'Remove Instrument',
                  onPressed: _bench.deleteSelected,
                  icon: const Icon(
                    Icons.delete_outline_rounded,
                    size: 20,
                    color: LumenColors.danger,
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _buildInstrumentPalette() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(10, 4, 10, 10),
      child: ShaderMask(
        shaderCallback: (bounds) => const LinearGradient(
          begin: Alignment.centerLeft,
          end: Alignment.centerRight,
          colors: [Colors.white, Colors.white, Colors.transparent],
          stops: [0.0, 0.90, 1.0],
        ).createShader(bounds),
        blendMode: BlendMode.dstIn,
        child: SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          padding: const EdgeInsets.only(right: 22),
          child: Row(
            children: [
              _SpawnChip(label: 'MIRROR', icon: Icons.linear_scale_rounded, color: LumenColors.brass, onTap: () => _spawnPiece(OpticType.mirror)),
              _SpawnChip(label: 'PRISM', icon: Icons.change_history_rounded, color: LumenColors.cyan, onTap: () => _spawnPiece(OpticType.prism)),
              _SpawnChip(label: 'SPLITTER', icon: Icons.call_split_rounded, color: LumenColors.violet, onTap: () => _spawnPiece(OpticType.splitter)),
              _SpawnChip(label: 'FILTER', icon: Icons.adjust_rounded, color: LumenColors.amber, onTap: () => _spawnPiece(OpticType.filter)),
              _SpawnChip(
                label: 'CRYSTAL',
                iconWidget: const QuartzFacetIcon(
                  size: 19,
                  lit: false,
                  unlitColor: LumenColors.emerald,
                ),
                color: LumenColors.emerald,
                onTap: () => _spawnPiece(OpticType.crystal),
              ),
              _SpawnChip(label: 'EMITTER', icon: Icons.flare_rounded, color: LumenColors.whiteBeam, onTap: () => _spawnPiece(OpticType.emitter)),
              _SpawnChip(label: 'STONE', icon: Icons.crop_square_rounded, color: LumenColors.inkSecondary, onTap: () => _spawnPiece(OpticType.occluder)),
            ],
          ),
        ),
      ),
    );
  }
}

class _LoomTopButton extends StatelessWidget {
  const _LoomTopButton({
    required this.icon,
    required this.tooltip,
    required this.onTap,
    this.accent = LumenColors.inkPrimary,
  });

  final IconData icon;
  final String tooltip;
  final VoidCallback? onTap;
  final Color accent;

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: tooltip,
      child: Semantics(
        button: true,
        enabled: onTap != null,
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
              child: Icon(icon, size: 20, color: accent),
            ),
          ),
        ),
      ),
    );
  }
}

class _SpawnChip extends StatelessWidget {
  const _SpawnChip({
    required this.label,
    this.icon,
    this.iconWidget,
    required this.color,
    required this.onTap,
  });

  final String label;
  final IconData? icon;
  final Widget? iconWidget;
  final Color color;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(right: 8),
      child: Semantics(
        button: true,
        label: 'Add $label',
        child: Material(
          color: LumenColors.surface,
          borderRadius: BorderRadius.circular(14),
          child: InkWell(
            onTap: onTap,
            borderRadius: BorderRadius.circular(14),
            child: Container(
              constraints: const BoxConstraints(minWidth: 74, minHeight: 56),
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: color.withValues(alpha: 0.40)),
              ),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                mainAxisSize: MainAxisSize.min,
                children: [
                  iconWidget ?? Icon(icon, size: 19, color: color),
                  const SizedBox(height: 3),
                  Text(
                    label,
                    style: const TextStyle(
                      fontFamily: 'LumenMono',
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                      letterSpacing: 0.6,
                      color: LumenColors.inkPrimary,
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
