import 'dart:ui';
import 'package:flutter/material.dart';
import '../../../app/theme.dart';
import '../../../core/optics/optical_models.dart';
import 'quartz_facet_icon.dart';

/// Radiant frosted-glass completion overlay with bespoke glowing QuartzFacetIcon
/// trio, spectral hairline accent, and machined optical glass CTA.
class VictoryOverlay extends StatelessWidget {
  const VictoryOverlay({
    super.key,
    required this.level,
    required this.moves,
    required this.facets,
    required this.hasNextLevel,
    required this.onReplay,
    required this.onNext,
    required this.onSanctuary,
  });

  final PuzzleLevel level;
  final int moves;
  final int facets;
  final bool hasNextLevel;
  final VoidCallback onReplay;
  final VoidCallback onNext;
  final VoidCallback onSanctuary;

  @override
  Widget build(BuildContext context) {
    final parLabel = switch (facets) {
      3 => 'PERFECT REFRACTION',
      2 => 'HARMONIC ALIGNMENT',
      _ => 'CRYSTALS AWAKENED',
    };

    return Positioned.fill(
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 7.5, sigmaY: 7.5),
        child: Container(
          color: LumenColors.obsidian.withValues(alpha: 0.52),
          alignment: Alignment.center,
          padding: const EdgeInsets.all(20),
          child: SingleChildScrollView(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 364),
              child: Container(
                clipBehavior: Clip.antiAlias,
                decoration: BoxDecoration(
                  color: LumenColors.surface.withValues(alpha: 0.94),
                  borderRadius: BorderRadius.circular(24),
                  border: Border.all(
                    color: LumenColors.cyan.withValues(alpha: 0.48),
                    width: 1.2,
                  ),
                  boxShadow: [
                    BoxShadow(
                      color: LumenColors.cyan.withValues(alpha: 0.16),
                      blurRadius: 34,
                      spreadRadius: 2,
                    ),
                  ],
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    // Spectral prism top accent edge
                    Container(
                      height: 2.2,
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
                    Padding(
                      padding: const EdgeInsets.fromLTRB(22, 22, 22, 20),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            level.code,
                            style: const TextStyle(
                              fontFamily: 'LumenMono',
                              fontSize: 12,
                              fontWeight: FontWeight.w700,
                              letterSpacing: 2.0,
                              color: LumenColors.brass,
                            ),
                          ),
                          const SizedBox(height: 6),
                          Text(
                            level.title,
                            textAlign: TextAlign.center,
                            style: Theme.of(context).textTheme.headlineSmall,
                          ),
                          const SizedBox(height: 18),
                          Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: List.generate(3, (idx) {
                              final lit = idx < facets;
                              return Padding(
                                padding: const EdgeInsets.symmetric(horizontal: 10),
                                child: QuartzFacetIcon(
                                  size: 38,
                                  lit: lit,
                                  glow: true,
                                  color: LumenColors.cyan,
                                  unlitColor: LumenColors.borderGlow,
                                ),
                              );
                            }),
                          ),
                          const SizedBox(height: 12),
                          Text(
                            parLabel,
                            style: const TextStyle(
                              fontFamily: 'LumenMono',
                              fontSize: 11.5,
                              fontWeight: FontWeight.w700,
                              letterSpacing: 1.6,
                              color: LumenColors.emerald,
                            ),
                          ),
                          const SizedBox(height: 14),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 14,
                              vertical: 10,
                            ),
                            decoration: BoxDecoration(
                              color: LumenColors.obsidian.withValues(alpha: 0.72),
                              borderRadius: BorderRadius.circular(14),
                              border: Border.all(color: LumenColors.borderSubtle),
                            ),
                            child: Row(
                              mainAxisAlignment: MainAxisAlignment.spaceAround,
                              children: [
                                _MetricPair(label: 'MOVES', value: '$moves'),
                                Container(
                                  width: 1,
                                  height: 24,
                                  color: LumenColors.borderSubtle,
                                ),
                                _MetricPair(label: 'PAR', value: '${level.par}'),
                                Container(
                                  width: 1,
                                  height: 24,
                                  color: LumenColors.borderSubtle,
                                ),
                                _MetricPair(label: 'FACETS', value: '$facets/3'),
                              ],
                            ),
                          ),
                          const SizedBox(height: 20),
                          Row(
                            children: [
                              Expanded(
                                child: ConstrainedBox(
                                  constraints: const BoxConstraints(minHeight: 48),
                                  child: OutlinedButton(
                                    onPressed: onReplay,
                                    style: OutlinedButton.styleFrom(
                                      foregroundColor: LumenColors.inkPrimary,
                                      side: const BorderSide(
                                        color: LumenColors.borderGlow,
                                      ),
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 10,
                                        vertical: 12,
                                      ),
                                      shape: RoundedRectangleBorder(
                                        borderRadius: BorderRadius.circular(16),
                                      ),
                                    ),
                                    child: const FittedBox(
                                      fit: BoxFit.scaleDown,
                                      child: Text(
                                        'REPLAY',
                                        style: TextStyle(
                                          fontFamily: 'LumenMono',
                                          fontSize: 12,
                                          fontWeight: FontWeight.w700,
                                          letterSpacing: 1.1,
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                flex: 2,
                                child: LuminousGlassButton(
                                  minHeight: 48,
                                  onPressed: hasNextLevel ? onNext : onSanctuary,
                                  child: FittedBox(
                                    fit: BoxFit.scaleDown,
                                    child: Text(
                                      hasNextLevel ? 'NEXT LEVEL' : 'SANCTUARY',
                                      style: const TextStyle(
                                        fontFamily: 'LumenSans',
                                        fontSize: 13,
                                        fontWeight: FontWeight.w700,
                                        letterSpacing: 1.6,
                                        color: LumenColors.obsidian,
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _MetricPair extends StatelessWidget {
  const _MetricPair({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          label,
          style: const TextStyle(
            fontFamily: 'LumenMono',
            fontSize: 11,
            color: LumenColors.inkSecondary,
            letterSpacing: 0.9,
          ),
        ),
        const SizedBox(height: 2),
        Text(
          value,
          style: const TextStyle(
            fontFamily: 'LumenMono',
            fontSize: 14,
            fontWeight: FontWeight.w700,
            color: LumenColors.inkPrimary,
          ),
        ),
      ],
    );
  }
}
