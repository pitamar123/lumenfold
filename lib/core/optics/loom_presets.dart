import 'optical_models.dart';
import 'spectral_color.dart';

class LoomPreset {
  const LoomPreset({
    required this.id,
    required this.name,
    required this.tagline,
    required this.cols,
    required this.rows,
    required this.pieces,
  });

  final String id;
  final String name;
  final String tagline;
  final int cols;
  final int rows;
  final List<OpticPiece> pieces;
}

/// Curated Light Loom sculptures + the live interactive Sanctuary Home sculpture.
class LoomPresets {
  LoomPresets._();

  /// Harmoniously awakened 4-crystal interactive sculpture rendered on Sanctuary Home:
  /// White beam -> Prism(2,3) -> Amber via Mirror(4,1) to Amber(6,1),
  /// Cyan via Splitter(4,3) to Cyan(6,3) & South into Violet(4,5),
  /// Rose SE uniting with Cyan in Violet(4,5) -> Mirror(5,6) -> Rose(6,5).
  /// All 4 crystals glow awakened with zero overload warnings on launch.
  static const List<OpticPiece> sanctuarySculpture = [
    OpticPiece(id: 'hs_e1', type: OpticType.emitter, x: 0, y: 3, angleDeg: 0, color: SpectralColor.white, movable: false, rotatable: false),
    OpticPiece(id: 'hs_p1', type: OpticType.prism, x: 2, y: 3, angleDeg: 0, movable: true, rotatable: true),
    OpticPiece(id: 'hs_m1', type: OpticType.mirror, x: 4, y: 1, angleDeg: 157.5, movable: true, rotatable: true),
    OpticPiece(id: 'hs_s1', type: OpticType.splitter, x: 4, y: 3, angleDeg: 45, movable: true, rotatable: true),
    OpticPiece(id: 'hs_m2', type: OpticType.mirror, x: 5, y: 6, angleDeg: 0, movable: true, rotatable: true),
    OpticPiece(id: 'hs_c1', type: OpticType.crystal, x: 6, y: 1, color: SpectralColor.amber, movable: false, rotatable: false),
    OpticPiece(id: 'hs_c2', type: OpticType.crystal, x: 6, y: 3, color: SpectralColor.cyan, movable: false, rotatable: false),
    OpticPiece(id: 'hs_c3', type: OpticType.crystal, x: 4, y: 5, color: SpectralColor.violet, movable: false, rotatable: false),
    OpticPiece(id: 'hs_c4', type: OpticType.crystal, x: 6, y: 5, color: SpectralColor.rose, movable: false, rotatable: false),
  ];

  static const List<LoomPreset> all = [
    LoomPreset(
      id: 'cathedral',
      name: 'Cathedral',
      tagline: 'Symmetrical stained-glass prism & twin splitters',
      cols: 7,
      rows: 9,
      pieces: [
        OpticPiece(id: 'l_e1', type: OpticType.emitter, x: 3, y: 0, angleDeg: 90, color: SpectralColor.white),
        OpticPiece(id: 'l_p1', type: OpticType.prism, x: 3, y: 2, angleDeg: 90),
        OpticPiece(id: 'l_s1', type: OpticType.splitter, x: 3, y: 5, angleDeg: 45),
        OpticPiece(id: 'l_s2', type: OpticType.splitter, x: 3, y: 7, angleDeg: 135),
        OpticPiece(id: 'l_m1', type: OpticType.mirror, x: 5, y: 4, angleDeg: 67.5),
        OpticPiece(id: 'l_m2', type: OpticType.mirror, x: 1, y: 4, angleDeg: 112.5),
        OpticPiece(id: 'l_c1', type: OpticType.crystal, x: 5, y: 5, color: SpectralColor.emerald),
        OpticPiece(id: 'l_c2', type: OpticType.crystal, x: 1, y: 7, color: SpectralColor.violet),
      ],
    ),
    LoomPreset(
      id: 'starburst',
      name: 'Starburst',
      tagline: 'Four-way chromatic confluence lattice',
      cols: 7,
      rows: 9,
      pieces: [
        OpticPiece(id: 'sb_e1', type: OpticType.emitter, x: 0, y: 4, angleDeg: 0, color: SpectralColor.white),
        OpticPiece(id: 'sb_e2', type: OpticType.emitter, x: 6, y: 4, angleDeg: 180, color: SpectralColor.white),
        OpticPiece(id: 'sb_p1', type: OpticType.prism, x: 2, y: 4, angleDeg: 0),
        OpticPiece(id: 'sb_p2', type: OpticType.prism, x: 4, y: 4, angleDeg: 180),
        OpticPiece(id: 'sb_m1', type: OpticType.mirror, x: 4, y: 2, angleDeg: 0),
        OpticPiece(id: 'sb_m2', type: OpticType.mirror, x: 2, y: 6, angleDeg: 0),
        OpticPiece(id: 'sb_c1', type: OpticType.crystal, x: 3, y: 3, color: SpectralColor.coral),
        OpticPiece(id: 'sb_c2', type: OpticType.crystal, x: 3, y: 5, color: SpectralColor.coral),
      ],
    ),
    LoomPreset(
      id: 'weaver',
      name: 'Prism Weaver',
      tagline: 'Cascading spectral fan across beveled mirrors',
      cols: 7,
      rows: 9,
      pieces: [
        OpticPiece(id: 'pw_e1', type: OpticType.emitter, x: 1, y: 1, angleDeg: 0, color: SpectralColor.white),
        OpticPiece(id: 'pw_m1', type: OpticType.mirror, x: 5, y: 1, angleDeg: 45),
        OpticPiece(id: 'pw_p1', type: OpticType.prism, x: 5, y: 3, angleDeg: 135),
        OpticPiece(id: 'pw_m2', type: OpticType.mirror, x: 1, y: 7, angleDeg: 45),
        OpticPiece(id: 'pw_s1', type: OpticType.splitter, x: 3, y: 5, angleDeg: 0),
        OpticPiece(id: 'pw_c1', type: OpticType.crystal, x: 3, y: 7, color: SpectralColor.amber),
        OpticPiece(id: 'pw_c2', type: OpticType.crystal, x: 5, y: 7, color: SpectralColor.cyan),
      ],
    ),
  ];
}
