import 'package:flutter/material.dart';
import '../../../app/theme.dart';
import '../../../core/optics/campaign_levels.dart';
import '../../../core/optics/optical_models.dart';
import '../app_controller.dart';
import 'quartz_facet_icon.dart';

/// 3-Chapter Constellation Level Atlas bottom sheet with bespoke QuartzFacetIcon
/// ratings, chapter progress counters, and luminous frontier NEXT spotlight.
class AtlasSheet extends StatelessWidget {
  const AtlasSheet({
    super.key,
    required this.app,
    required this.onSelectLevel,
  });

  final AppController app;
  final void Function(PuzzleLevel level) onSelectLevel;

  @override
  Widget build(BuildContext context) {
    return DraggableScrollableSheet(
      expand: false,
      initialChildSize: 0.78,
      minChildSize: 0.5,
      maxChildSize: 0.92,
      builder: (context, scrollController) {
        return ListenableBuilder(
          listenable: app,
          builder: (context, _) {
            final frontierId = app.nextCampaignLevel.id;
            final chapters = [
              (1, 'I · FIRST LIGHT', 'Mirrors, basalt corridors & diagonal geometry', LumenColors.whiteBeam),
              (2, 'II · CHROMATIC', 'Chromatic lenses & flint-glass prism dispersion', LumenColors.amber),
              (3, 'III · CONFLUENCE', 'Beam splitters & additive spectral synthesis', LumenColors.emerald),
            ];

            return SafeArea(
              top: false,
              child: Column(
                children: [
                  const SizedBox(height: 10),
                  Container(
                    width: 40,
                    height: 4,
                    decoration: BoxDecoration(
                      color: LumenColors.borderGlow,
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(20, 14, 14, 10),
                    child: Row(
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Text(
                                'OPTICAL ATLAS',
                                style: TextStyle(
                                  fontFamily: 'LumenMono',
                                  fontSize: 13,
                                  fontWeight: FontWeight.w700,
                                  letterSpacing: 2.0,
                                  color: LumenColors.inkPrimary,
                                ),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                '${app.completedCampaignCount}/${CampaignLevels.verified.length} Solved · ${app.totalFacetsEarned}/${app.maxCampaignFacets} Facets',
                                style: const TextStyle(
                                  fontFamily: 'LumenMono',
                                  fontSize: 11.5,
                                  color: LumenColors.brass,
                                ),
                              ),
                            ],
                          ),
                        ),
                        IconButton(
                          tooltip: 'Close Atlas',
                          onPressed: () => Navigator.of(context).pop(),
                          icon: const Icon(
                            Icons.close_rounded,
                            color: LumenColors.inkSecondary,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const Divider(height: 1),
                  Expanded(
                    child: ListView.builder(
                      controller: scrollController,
                      padding: const EdgeInsets.fromLTRB(16, 14, 16, 24),
                      itemCount: chapters.length,
                      itemBuilder: (context, idx) {
                        final (num, heading, desc, accent) = chapters[idx];
                        final levels = CampaignLevels.verified
                            .where((l) => l.chapter == num)
                            .toList();
                        final chapterDone = app.completedInChapter(num);

                        return Padding(
                          padding: const EdgeInsets.only(bottom: 20),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  Container(
                                    width: 8,
                                    height: 8,
                                    decoration: BoxDecoration(
                                      color: accent,
                                      shape: BoxShape.circle,
                                    ),
                                  ),
                                  const SizedBox(width: 8),
                                  Expanded(
                                    child: Text(
                                      heading,
                                      style: TextStyle(
                                        fontFamily: 'LumenMono',
                                        fontSize: 12,
                                        fontWeight: FontWeight.w700,
                                        letterSpacing: 1.5,
                                        color: accent,
                                      ),
                                    ),
                                  ),
                                  Text(
                                    '$chapterDone/${levels.length}',
                                    style: const TextStyle(
                                      fontFamily: 'LumenMono',
                                      fontSize: 11.5,
                                      fontWeight: FontWeight.w700,
                                      color: LumenColors.inkSecondary,
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 3),
                              Text(
                                desc,
                                style: const TextStyle(
                                  fontSize: 12.5,
                                  color: LumenColors.inkSecondary,
                                ),
                              ),
                              const SizedBox(height: 10),
                              GridView.builder(
                                shrinkWrap: true,
                                physics: const NeverScrollableScrollPhysics(),
                                gridDelegate:
                                    const SliverGridDelegateWithFixedCrossAxisCount(
                                  crossAxisCount: 4,
                                  mainAxisSpacing: 8,
                                  crossAxisSpacing: 8,
                                  childAspectRatio: 0.96,
                                ),
                                itemCount: levels.length,
                                itemBuilder: (context, i) {
                                  final lvl = levels[i];
                                  final rec = app.recordFor(lvl.id);
                                  final solved = rec != null;
                                  final isNext = !solved && lvl.id == frontierId;

                                  return Semantics(
                                    button: true,
                                    label:
                                        'Level ${lvl.code} ${lvl.title}, ${solved ? "${rec.facets} of 3 facets" : (isNext ? "next level" : "unsolved")}',
                                    child: Material(
                                      color: solved
                                          ? LumenColors.surfaceElevated
                                          : (isNext
                                              ? LumenColors.cyan.withValues(alpha: 0.12)
                                              : LumenColors.obsidian.withValues(alpha: 0.78)),
                                      borderRadius: BorderRadius.circular(14),
                                      child: InkWell(
                                        borderRadius: BorderRadius.circular(14),
                                        onTap: () {
                                          Navigator.of(context).pop();
                                          onSelectLevel(lvl);
                                        },
                                        child: Container(
                                          padding: const EdgeInsets.all(6),
                                          decoration: BoxDecoration(
                                            borderRadius: BorderRadius.circular(14),
                                            border: Border.all(
                                              width: isNext ? 1.5 : 1.0,
                                              color: isNext
                                                  ? LumenColors.cyan
                                                  : (solved
                                                      ? accent.withValues(alpha: 0.62)
                                                      : LumenColors.borderSubtle),
                                            ),
                                          ),
                                          child: Column(
                                            mainAxisAlignment:
                                                MainAxisAlignment.center,
                                            children: [
                                              FittedBox(
                                                fit: BoxFit.scaleDown,
                                                child: Text(
                                                  lvl.numberInChapter
                                                      .toString()
                                                      .padLeft(2, '0'),
                                                  style: TextStyle(
                                                    fontFamily: 'LumenMono',
                                                    fontSize: 15,
                                                    fontWeight: FontWeight.w700,
                                                    color: (solved || isNext)
                                                        ? LumenColors.inkPrimary
                                                        : LumenColors.inkSecondary,
                                                  ),
                                                ),
                                              ),
                                              const SizedBox(height: 5),
                                              if (isNext)
                                                const Text(
                                                  'NEXT',
                                                  style: TextStyle(
                                                    fontFamily: 'LumenMono',
                                                    fontSize: 10.5,
                                                    fontWeight: FontWeight.w700,
                                                    letterSpacing: 0.8,
                                                    color: LumenColors.cyan,
                                                  ),
                                                )
                                              else
                                                Row(
                                                  mainAxisAlignment:
                                                      MainAxisAlignment.center,
                                                  children: List.generate(3, (f) {
                                                    final lit =
                                                        rec != null && f < rec.facets;
                                                    return Padding(
                                                      padding:
                                                          const EdgeInsets.symmetric(
                                                        horizontal: 2,
                                                      ),
                                                      child: QuartzFacetIcon(
                                                        size: 11,
                                                        lit: lit,
                                                        color: LumenColors.cyan,
                                                        unlitColor:
                                                            LumenColors.borderGlow,
                                                      ),
                                                    );
                                                  }),
                                                ),
                                            ],
                                          ),
                                        ),
                                      ),
                                    ),
                                  );
                                },
                              ),
                            ],
                          ),
                        );
                      },
                    ),
                  ),
                ],
              ),
            );
          },
        );
      },
    );
  }
}
