import 'package:flutter/material.dart';
import '../core/optics/spectral_color.dart';

/// Carl Zeiss Optical Bench x Teenage Engineering visual design tokens.
/// All ink tokens verified >= 4.5:1 WCAG AA contrast on obsidian & surface cards.
class LumenColors {
  LumenColors._();

  static const Color obsidian = Color(0xFF06080E);
  static const Color sapphireDeep = Color(0xFF0C1322);
  static const Color surface = Color(0xFF101829);
  static const Color surfaceElevated = Color(0xFF162138);
  static const Color benchGrid = Color(0xFF182540);
  static const Color benchTick = Color(0xFF283A5E);

  static const Color inkPrimary = Color(0xFFF2F5FA);
  static const Color inkSecondary = Color(0xFF9EB0CC);
  // Lightened from #617392 -> #8396B7 for >= 5.6:1 WCAG AA contrast on #101829 surface.
  static const Color inkMuted = Color(0xFF8396B7);

  static const Color brass = Color(0xFFCFA86E);
  static const Color brassHighlight = Color(0xFFEDD09E);
  static const Color brassShadow = Color(0xFF705734);

  static const Color glassEdge = Color(0xFFDCEBFF);
  static const Color glassFill = Color(0x289AD4FF);

  static const Color whiteBeam = Color(0xFFFFF7E8);
  static const Color amber = Color(0xFFFFB547);
  static const Color cyan = Color(0xFF38E8FF);
  static const Color ctaStart = Color(0xFF4BE2F5);
  static const Color ctaEnd = Color(0xFF1CB2D0);
  static const Color rose = Color(0xFFFF4D8D);
  static const Color emerald = Color(0xFF3DFFA2);
  static const Color violet = Color(0xFFA66BFF);
  static const Color coral = Color(0xFFFF7A59);

  static const Color danger = Color(0xFFFF5E73);
  static const Color borderSubtle = Color(0xFF22314F);
  static const Color borderGlow = Color(0xFF3F5988);
}

/// Presentation-layer Color bridge keeping core/optics/ 100% pure Dart.
extension SpectralColorPresentation on SpectralColor {
  Color get color => Color(argb);
}

class LumenTheme {
  LumenTheme._();

  static ThemeData build() {
    const colorScheme = ColorScheme.dark(
      brightness: Brightness.dark,
      primary: LumenColors.cyan,
      onPrimary: LumenColors.obsidian,
      secondary: LumenColors.brass,
      onSecondary: LumenColors.obsidian,
      tertiary: LumenColors.amber,
      surface: LumenColors.surface,
      onSurface: LumenColors.inkPrimary,
      error: LumenColors.danger,
      onError: LumenColors.obsidian,
      outline: LumenColors.borderSubtle,
      outlineVariant: LumenColors.borderSubtle,
    );

    return ThemeData(
      useMaterial3: true,
      brightness: Brightness.dark,
      colorScheme: colorScheme,
      scaffoldBackgroundColor: LumenColors.obsidian,
      fontFamily: 'LumenSans',
      textTheme: const TextTheme(
        displaySmall: TextStyle(
          fontFamily: 'LumenSans',
          fontSize: 30,
          fontWeight: FontWeight.w300,
          letterSpacing: 6.5,
          color: LumenColors.inkPrimary,
          height: 1.15,
        ),
        headlineSmall: TextStyle(
          fontFamily: 'LumenSans',
          fontSize: 20,
          fontWeight: FontWeight.w500,
          letterSpacing: 1.6,
          color: LumenColors.inkPrimary,
        ),
        titleMedium: TextStyle(
          fontFamily: 'LumenSans',
          fontSize: 15,
          fontWeight: FontWeight.w500,
          letterSpacing: 0.6,
          color: LumenColors.inkPrimary,
        ),
        bodyMedium: TextStyle(
          fontFamily: 'LumenSans',
          fontSize: 14,
          fontWeight: FontWeight.w400,
          color: LumenColors.inkSecondary,
          height: 1.4,
        ),
        labelLarge: TextStyle(
          fontFamily: 'LumenMono',
          fontSize: 13,
          fontWeight: FontWeight.w700,
          letterSpacing: 1.4,
          color: LumenColors.inkPrimary,
          fontFeatures: [FontFeature.tabularFigures()],
        ),
        labelSmall: TextStyle(
          fontFamily: 'LumenMono',
          fontSize: 11,
          fontWeight: FontWeight.w400,
          letterSpacing: 1.1,
          color: LumenColors.inkSecondary,
          fontFeatures: [FontFeature.tabularFigures()],
        ),
      ),
      dividerColor: LumenColors.borderSubtle,
      dividerTheme: const DividerThemeData(
        color: LumenColors.borderSubtle,
        thickness: 1.0,
        space: 1.0,
      ),
      bottomSheetTheme: const BottomSheetThemeData(
        backgroundColor: LumenColors.surface,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
        ),
      ),
    );
  }
}
