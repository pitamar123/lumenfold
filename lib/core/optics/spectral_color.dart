/// Pure-Dart 3-bit additive optical spectrum model (zero UI/Flutter dependencies):
/// bit 0 = Amber (1), bit 1 = Cyan (2), bit 2 = Rose (4).
/// Combining channels produces harmonic optical mixes:
/// Amber + Cyan = Emerald (3), Cyan + Rose = Violet (6),
/// Amber + Rose = Coral (5), All three = Pure White (7).
enum SpectralColor {
  amber(1, 'Amber', 'A', 0xFFFFB547, 523.25),      // C5
  cyan(2, 'Cyan', 'C', 0xFF38E8FF, 659.25),         // E5
  emerald(3, 'Emerald', 'E', 0xFF3DFFA2, 783.99),   // G5
  rose(4, 'Rose', 'R', 0xFFFF4D8D, 587.33),         // D5
  coral(5, 'Coral', 'O', 0xFFFF7A59, 739.99),       // F#5
  violet(6, 'Violet', 'V', 0xFFA66BFF, 880.00),     // A5
  white(7, 'White', 'W', 0xFFFFF7E8, 987.77);       // B5

  const SpectralColor(
    this.mask,
    this.label,
    this.shortCode,
    this.argb,
    this.harmonicHz,
  );

  final int mask;
  final String label;
  final String shortCode;
  final int argb;
  final double harmonicHz;

  bool get isPrimary => mask == 1 || mask == 2 || mask == 4;
  bool get isComposite => !isPrimary;

  bool get hasAmber => (mask & 1) != 0;
  bool get hasCyan => (mask & 2) != 0;
  bool get hasRose => (mask & 4) != 0;

  static SpectralColor? fromMask(int mask) {
    final clean = mask & 7;
    if (clean == 0) return null;
    for (final c in values) {
      if (c.mask == clean) return c;
    }
    return null;
  }

  static SpectralColor fromJson(String? name) {
    for (final c in values) {
      if (c.name == name) return c;
    }
    return SpectralColor.white;
  }

  /// Swaps Amber (bit 0) and Rose (bit 2) channels to preserve prism chirality
  /// under odd-axis geometric reflections.
  SpectralColor swapAmberRose() {
    final a = (mask & 1) != 0 ? 4 : 0;
    final c = mask & 2;
    final r = (mask & 4) != 0 ? 1 : 0;
    return fromMask(a | c | r)!;
  }

  SpectralColor? filteredBy(SpectralColor filter) {
    return fromMask(mask & filter.mask);
  }

  SpectralColor combinedWith(SpectralColor other) {
    return fromMask(mask | other.mask)!;
  }

  List<SpectralColor> get primaryComponents {
    final result = <SpectralColor>[];
    if (hasAmber) result.add(SpectralColor.amber);
    if (hasCyan) result.add(SpectralColor.cyan);
    if (hasRose) result.add(SpectralColor.rose);
    return result;
  }
}
