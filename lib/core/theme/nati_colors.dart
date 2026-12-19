import 'package:material_ui/material_ui.dart';

/// Semantic colour tokens for Geez Bid.
@immutable
class NatiColors extends ThemeExtension<NatiColors> {
  const NatiColors({
    required this.inkDark,
    required this.inkDarkEnd,
    required this.onInkDark,
    required this.accent,
    required this.accentText,
    required this.accentTint,
    required this.onAccentTint,
    required this.success,
    required this.successText,
    required this.successTint,
    required this.onSuccessTint,
    required this.amber,
    required this.amberText,
    required this.amberTint,
    required this.onAmberTint,
    required this.danger,
    required this.dangerText,
    required this.dangerTint,
    required this.onDangerTint,
    required this.background,
    required this.surface,
    required this.surfaceMuted,
    required this.textPrimary,
    required this.textSecondary,
    required this.textTertiary,
    required this.border,
    required this.borderStrong,
    required this.productBackdrop,
    required this.shimmerBase,
    required this.shimmerHighlight,
  });

  final Color inkDark;
  final Color inkDarkEnd;
  final Color onInkDark;
  final Color accent;
  final Color accentText;
  final Color accentTint;
  final Color onAccentTint;
  final Color success;
  final Color successText;
  final Color successTint;
  final Color onSuccessTint;
  final Color amber;
  final Color amberText;
  final Color amberTint;
  final Color onAmberTint;
  final Color danger;
  final Color dangerText;
  final Color dangerTint;
  final Color onDangerTint;
  final Color background;
  final Color surface;
  final Color surfaceMuted;
  final Color textPrimary;
  final Color textSecondary;
  final Color textTertiary;
  final Color border;
  final Color borderStrong;
  final Color productBackdrop;
  final Color shimmerBase;
  final Color shimmerHighlight;

  /// Warm paper, deep ink, vermilion signal and brass for headline lots —
  /// an auction-catalogue palette rather than stock UI blues.
  static const NatiColors light = NatiColors(
    inkDark: Color(0xFF17150F),
    inkDarkEnd: Color(0xFF26221A),
    onInkDark: Color(0xFFF6F2EA),
    accent: Color(0xFFC8462A),
    accentText: Color(0xFFAE3A20),
    // Tints read as calm sand so info panels don't look like warnings.
    accentTint: Color(0xFFEFE7D8),
    onAccentTint: Color(0xFF4A3622),
    success: Color(0xFF2F6B4F),
    successText: Color(0xFF285E45),
    successTint: Color(0xFFE1ECE3),
    onSuccessTint: Color(0xFF1D4734),
    amber: Color(0xFFB8862F),
    amberText: Color(0xFF85601A),
    amberTint: Color(0xFFF1E7CF),
    onAmberTint: Color(0xFF5A4011),
    danger: Color(0xFF9E1B32),
    dangerText: Color(0xFF931A2F),
    dangerTint: Color(0xFFF5E0E2),
    onDangerTint: Color(0xFF6B1222),
    background: Color(0xFFF4F1EA),
    surface: Color(0xFFFCFBF7),
    surfaceMuted: Color(0xFFECE7DC),
    textPrimary: Color(0xFF17150F),
    textSecondary: Color(0xFF555047),
    textTertiary: Color(0xFF6E685D),
    border: Color(0xFFE3DDD0),
    borderStrong: Color(0xFFCDC5B4),
    productBackdrop: Color(0xFFEBE7DE),
    shimmerBase: Color(0xFFE6E0D3),
    shimmerHighlight: Color(0xFFF4F1EA),
  );

  static const NatiColors dark = NatiColors(
    inkDark: Color(0xFF23201A),
    inkDarkEnd: Color(0xFF181611),
    onInkDark: Color(0xFFF3EFE6),
    accent: Color(0xFFE0613F),
    accentText: Color(0xFFF08263),
    accentTint: Color(0xFF2B261E),
    onAccentTint: Color(0xFFEADFCB),
    success: Color(0xFF4C9A72),
    successText: Color(0xFF79C29B),
    successTint: Color(0xFF16291F),
    onSuccessTint: Color(0xFFCDEBD8),
    amber: Color(0xFFD4A54E),
    amberText: Color(0xFFE2B866),
    amberTint: Color(0xFF33280F),
    onAmberTint: Color(0xFFF3E3BD),
    danger: Color(0xFFC2415A),
    dangerText: Color(0xFFEE8C9C),
    dangerTint: Color(0xFF3A1219),
    onDangerTint: Color(0xFFF7D3D9),
    background: Color(0xFF12110E),
    surface: Color(0xFF1B1A16),
    surfaceMuted: Color(0xFF26241F),
    textPrimary: Color(0xFFF3EFE6),
    textSecondary: Color(0xFFC9C2B4),
    textTertiary: Color(0xFF9C9586),
    border: Color(0xFF2E2B25),
    borderStrong: Color(0xFF3F3B33),
    productBackdrop: Color(0xFF22201B),
    shimmerBase: Color(0xFF26241F),
    shimmerHighlight: Color(0xFF34312A),
  );

  @override
  NatiColors copyWith({
    Color? inkDark,
    Color? inkDarkEnd,
    Color? onInkDark,
    Color? accent,
    Color? accentText,
    Color? accentTint,
    Color? onAccentTint,
    Color? success,
    Color? successText,
    Color? successTint,
    Color? onSuccessTint,
    Color? amber,
    Color? amberText,
    Color? amberTint,
    Color? onAmberTint,
    Color? danger,
    Color? dangerText,
    Color? dangerTint,
    Color? onDangerTint,
    Color? background,
    Color? surface,
    Color? surfaceMuted,
    Color? textPrimary,
    Color? textSecondary,
    Color? textTertiary,
    Color? border,
    Color? borderStrong,
    Color? productBackdrop,
    Color? shimmerBase,
    Color? shimmerHighlight,
  }) {
    return NatiColors(
      inkDark: inkDark ?? this.inkDark,
      inkDarkEnd: inkDarkEnd ?? this.inkDarkEnd,
      onInkDark: onInkDark ?? this.onInkDark,
      accent: accent ?? this.accent,
      accentText: accentText ?? this.accentText,
      accentTint: accentTint ?? this.accentTint,
      onAccentTint: onAccentTint ?? this.onAccentTint,
      success: success ?? this.success,
      successText: successText ?? this.successText,
      successTint: successTint ?? this.successTint,
      onSuccessTint: onSuccessTint ?? this.onSuccessTint,
      amber: amber ?? this.amber,
      amberText: amberText ?? this.amberText,
      amberTint: amberTint ?? this.amberTint,
      onAmberTint: onAmberTint ?? this.onAmberTint,
      danger: danger ?? this.danger,
      dangerText: dangerText ?? this.dangerText,
      dangerTint: dangerTint ?? this.dangerTint,
      onDangerTint: onDangerTint ?? this.onDangerTint,
      background: background ?? this.background,
      surface: surface ?? this.surface,
      surfaceMuted: surfaceMuted ?? this.surfaceMuted,
      textPrimary: textPrimary ?? this.textPrimary,
      textSecondary: textSecondary ?? this.textSecondary,
      textTertiary: textTertiary ?? this.textTertiary,
      border: border ?? this.border,
      borderStrong: borderStrong ?? this.borderStrong,
      productBackdrop: productBackdrop ?? this.productBackdrop,
      shimmerBase: shimmerBase ?? this.shimmerBase,
      shimmerHighlight: shimmerHighlight ?? this.shimmerHighlight,
    );
  }

  @override
  NatiColors lerp(ThemeExtension<NatiColors>? other, double t) {
    if (other is! NatiColors) return this;
    return NatiColors(
      inkDark: Color.lerp(inkDark, other.inkDark, t)!,
      inkDarkEnd: Color.lerp(inkDarkEnd, other.inkDarkEnd, t)!,
      onInkDark: Color.lerp(onInkDark, other.onInkDark, t)!,
      accent: Color.lerp(accent, other.accent, t)!,
      accentText: Color.lerp(accentText, other.accentText, t)!,
      accentTint: Color.lerp(accentTint, other.accentTint, t)!,
      onAccentTint: Color.lerp(onAccentTint, other.onAccentTint, t)!,
      success: Color.lerp(success, other.success, t)!,
      successText: Color.lerp(successText, other.successText, t)!,
      successTint: Color.lerp(successTint, other.successTint, t)!,
      onSuccessTint: Color.lerp(onSuccessTint, other.onSuccessTint, t)!,
      amber: Color.lerp(amber, other.amber, t)!,
      amberText: Color.lerp(amberText, other.amberText, t)!,
      amberTint: Color.lerp(amberTint, other.amberTint, t)!,
      onAmberTint: Color.lerp(onAmberTint, other.onAmberTint, t)!,
      danger: Color.lerp(danger, other.danger, t)!,
      dangerText: Color.lerp(dangerText, other.dangerText, t)!,
      dangerTint: Color.lerp(dangerTint, other.dangerTint, t)!,
      onDangerTint: Color.lerp(onDangerTint, other.onDangerTint, t)!,
      background: Color.lerp(background, other.background, t)!,
      surface: Color.lerp(surface, other.surface, t)!,
      surfaceMuted: Color.lerp(surfaceMuted, other.surfaceMuted, t)!,
      textPrimary: Color.lerp(textPrimary, other.textPrimary, t)!,
      textSecondary: Color.lerp(textSecondary, other.textSecondary, t)!,
      textTertiary: Color.lerp(textTertiary, other.textTertiary, t)!,
      border: Color.lerp(border, other.border, t)!,
      borderStrong: Color.lerp(borderStrong, other.borderStrong, t)!,
      productBackdrop: Color.lerp(productBackdrop, other.productBackdrop, t)!,
      shimmerBase: Color.lerp(shimmerBase, other.shimmerBase, t)!,
      shimmerHighlight: Color.lerp(
        shimmerHighlight,
        other.shimmerHighlight,
        t,
      )!,
    );
  }
}

extension NatiColorsContext on BuildContext {
  NatiColors get natiColors => Theme.of(this).extension<NatiColors>()!;
}
