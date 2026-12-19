import 'package:material_ui/material_ui.dart';
import 'package:google_fonts/google_fonts.dart';

import 'nati_colors.dart';

/// Two-voice type system:
/// * `InstrumentSerif` for display & headlines — the auction-catalogue voice.
/// * `Outfit` for interface text, with tabular figures for ETB amounts,
///   bids, ticket IDs and timers.
abstract final class NatiTypography {
  static bool _runtimeFetchingDisabled = false;

  static const String serifFamily = 'InstrumentSerif';
  static const String sansFamily = 'Outfit';
  static const List<String> _sansFallback = ['Roboto', 'sans-serif'];
  static const List<String> _serifFallback = ['Georgia', 'serif'];

  static void configureFontPolicy({bool allowRuntimeFetching = false}) {
    if (!_runtimeFetchingDisabled && !allowRuntimeFetching) {
      GoogleFonts.config.allowRuntimeFetching = false;
      _runtimeFetchingDisabled = true;
    }
  }

  static TextTheme buildTextTheme(NatiColors colors) {
    configureFontPolicy(allowRuntimeFetching: false);

    return TextTheme(
      displayLarge: TextStyle(
        fontFamily: serifFamily,
        fontFamilyFallback: _serifFallback,
        fontSize: 38,
        height: 1.04,
        fontWeight: FontWeight.w400,
        letterSpacing: -0.6,
        color: colors.textPrimary,
      ),
      headlineMedium: TextStyle(
        fontFamily: serifFamily,
        fontFamilyFallback: _serifFallback,
        fontSize: 30,
        height: 1.08,
        fontWeight: FontWeight.w400,
        letterSpacing: -0.4,
        color: colors.textPrimary,
      ),
      titleLarge: TextStyle(
        fontFamily: sansFamily,
        fontFamilyFallback: _sansFallback,
        fontSize: 18,
        height: 1.26,
        fontWeight: FontWeight.w600,
        letterSpacing: -0.2,
        color: colors.textPrimary,
      ),
      titleMedium: TextStyle(
        fontFamily: sansFamily,
        fontFamilyFallback: _sansFallback,
        fontSize: 16,
        height: 1.32,
        fontWeight: FontWeight.w600,
        letterSpacing: -0.1,
        color: colors.textPrimary,
      ),
      bodyLarge: TextStyle(
        fontFamily: sansFamily,
        fontFamilyFallback: _sansFallback,
        fontSize: 15.5,
        height: 1.5,
        fontWeight: FontWeight.w400,
        color: colors.textPrimary,
      ),
      bodyMedium: TextStyle(
        fontFamily: sansFamily,
        fontFamilyFallback: _sansFallback,
        fontSize: 14,
        height: 1.45,
        fontWeight: FontWeight.w400,
        color: colors.textSecondary,
      ),
      labelLarge: TextStyle(
        fontFamily: sansFamily,
        fontFamilyFallback: _sansFallback,
        fontSize: 14.5,
        height: 1.22,
        fontWeight: FontWeight.w600,
        letterSpacing: 0,
        color: colors.textPrimary,
      ),
      labelSmall: TextStyle(
        fontFamily: sansFamily,
        fontFamilyFallback: _sansFallback,
        fontSize: 12,
        height: 1.25,
        fontWeight: FontWeight.w500,
        letterSpacing: 0.15,
        color: colors.textSecondary,
      ),
    );
  }

  /// Applies tabular numerals for currency, bids, and live timers.
  static TextStyle tabular(TextStyle style) {
    return style.copyWith(fontFeatures: const [FontFeature.tabularFigures()]);
  }

  /// Serif display voice at an arbitrary size (single weight by design).
  static TextStyle serif({
    required double fontSize,
    required Color color,
    bool italic = false,
    double height = 1.08,
    double letterSpacing = -0.3,
  }) {
    return TextStyle(
      fontFamily: serifFamily,
      fontFamilyFallback: _serifFallback,
      fontSize: fontSize,
      height: height,
      fontWeight: FontWeight.w400,
      fontStyle: italic ? FontStyle.italic : FontStyle.normal,
      letterSpacing: letterSpacing,
      color: color,
    );
  }

  /// Small-caps catalogue label: "LOT 021 · MOBILITY".
  static TextStyle eyebrow({required Color color, double fontSize = 10.5}) {
    return TextStyle(
      fontFamily: sansFamily,
      fontFamilyFallback: _sansFallback,
      fontSize: fontSize,
      height: 1.2,
      fontWeight: FontWeight.w600,
      letterSpacing: 1.3,
      color: color,
      fontFeatures: const [FontFeature.tabularFigures()],
    );
  }
}
