import 'package:material_ui/material_ui.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import 'nati_colors.dart';
import 'nati_spacing.dart';
import 'nati_typography.dart';

/// Material 3 light & dark theme factory built on Pearl Alabaster,
/// Obsidian Ink, and Electric Royal Cobalt.
abstract final class NatiTheme {
  static ThemeData light() =>
      _buildTheme(brightness: Brightness.light, colors: NatiColors.light);

  static ThemeData dark() =>
      _buildTheme(brightness: Brightness.dark, colors: NatiColors.dark);

  static ThemeData _buildTheme({
    required Brightness brightness,
    required NatiColors colors,
  }) {
    final textTheme = NatiTypography.buildTextTheme(colors);
    final isDark = brightness == Brightness.dark;

    final colorScheme = ColorScheme(
      brightness: brightness,
      primary: colors.accent,
      onPrimary: Colors.white,
      primaryContainer: colors.accentTint,
      onPrimaryContainer: colors.onAccentTint,
      secondary: colors.inkDark,
      onSecondary: colors.onInkDark,
      secondaryContainer: colors.surfaceMuted,
      onSecondaryContainer: colors.textPrimary,
      tertiary: colors.success,
      onTertiary: Colors.white,
      tertiaryContainer: colors.successTint,
      onTertiaryContainer: colors.onSuccessTint,
      error: colors.danger,
      onError: Colors.white,
      errorContainer: colors.dangerTint,
      onErrorContainer: colors.onDangerTint,
      surface: colors.surface,
      onSurface: colors.textPrimary,
      surfaceContainerHighest: colors.surfaceMuted,
      onSurfaceVariant: colors.textSecondary,
      outline: colors.border,
      outlineVariant: colors.borderStrong,
      shadow: Colors.black,
      scrim: Colors.black,
      inverseSurface: colors.inkDark,
      onInverseSurface: colors.onInkDark,
      inversePrimary: colors.accentText,
    );

    return ThemeData(
      useMaterial3: true,
      brightness: brightness,
      colorScheme: colorScheme,
      scaffoldBackgroundColor: colors.background,
      textTheme: textTheme,
      extensions: [colors],
      appBarTheme: AppBarTheme(
        elevation: 0,
        scrolledUnderElevation: 0,
        backgroundColor: colors.background,
        foregroundColor: colors.textPrimary,
        surfaceTintColor: Colors.transparent,
        centerTitle: false,
        titleTextStyle: textTheme.titleLarge,
      ),
      actionIconTheme: ActionIconThemeData(
        backButtonIconBuilder: (_) => Icon(
          LucideIcons.arrowLeft,
          size: NatiIconSizes.md,
          color: colors.textPrimary,
        ),
        closeButtonIconBuilder: (_) => Icon(
          LucideIcons.x,
          size: NatiIconSizes.md,
          color: colors.textPrimary,
        ),
      ),
      switchTheme: SwitchThemeData(
        thumbColor: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.selected)) {
            return Colors.white;
          }
          return colors.textSecondary;
        }),
        trackColor: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.selected)) {
            return colors.accent;
          }
          return colors.surfaceMuted;
        }),
        trackOutlineColor: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.selected)) {
            return colors.accent;
          }
          return colors.borderStrong;
        }),
      ),
      cardTheme: CardThemeData(
        elevation: 0,
        color: colors.surface,
        surfaceTintColor: Colors.transparent,
        margin: EdgeInsets.zero,
        shape: RoundedRectangleBorder(
          borderRadius: NatiRadii.borderMd,
          side: BorderSide(color: colors.border, width: 1),
        ),
      ),
      dividerTheme: DividerThemeData(
        color: colors.border,
        thickness: 1,
        space: 1,
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: colors.surface,
        contentPadding: const EdgeInsets.symmetric(
          horizontal: NatiSpacing.md,
          vertical: 15,
        ),
        labelStyle: textTheme.bodyMedium?.copyWith(color: colors.textSecondary),
        hintStyle: textTheme.bodyMedium?.copyWith(color: colors.textTertiary),
        helperStyle: textTheme.labelSmall?.copyWith(
          color: colors.textSecondary,
          fontWeight: FontWeight.w400,
        ),
        errorStyle: textTheme.labelSmall?.copyWith(
          color: colors.dangerText,
          fontWeight: FontWeight.w600,
        ),
        border: OutlineInputBorder(
          borderRadius: NatiRadii.borderMd,
          borderSide: BorderSide(color: colors.border, width: 1),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: NatiRadii.borderMd,
          borderSide: BorderSide(color: colors.border, width: 1),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: NatiRadii.borderMd,
          borderSide: BorderSide(
            color: isDark ? colors.accentText : colors.accent,
            width: 1.8,
          ),
        ),
        errorBorder: OutlineInputBorder(
          borderRadius: NatiRadii.borderMd,
          borderSide: BorderSide(color: colors.danger, width: 1.4),
        ),
        focusedErrorBorder: OutlineInputBorder(
          borderRadius: NatiRadii.borderMd,
          borderSide: BorderSide(color: colors.danger, width: 1.8),
        ),
      ),
      navigationRailTheme: NavigationRailThemeData(
        backgroundColor: colors.surface,
        indicatorColor: colors.accentTint,
        selectedIconTheme: IconThemeData(color: colors.onAccentTint, size: 22),
        unselectedIconTheme: IconThemeData(
          color: colors.textSecondary,
          size: 22,
        ),
        selectedLabelTextStyle: textTheme.labelSmall?.copyWith(
          color: colors.textPrimary,
          fontWeight: FontWeight.w700,
        ),
        unselectedLabelTextStyle: textTheme.labelSmall?.copyWith(
          color: colors.textSecondary,
          fontWeight: FontWeight.w500,
        ),
      ),
      snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        backgroundColor: colors.inkDark,
        contentTextStyle: textTheme.bodyMedium?.copyWith(
          color: colors.onInkDark,
        ),
        shape: const RoundedRectangleBorder(borderRadius: NatiRadii.borderSm),
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: colors.surface,
        surfaceTintColor: Colors.transparent,
        shape: const RoundedRectangleBorder(borderRadius: NatiRadii.borderLg),
      ),
      bottomSheetTheme: BottomSheetThemeData(
        backgroundColor: colors.surface,
        surfaceTintColor: Colors.transparent,
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
        ),
      ),
    );
  }
}
