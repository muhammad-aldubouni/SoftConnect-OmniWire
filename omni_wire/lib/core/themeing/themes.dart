import 'package:state_shell/material.dart';

abstract class EnterpriseColors {
  /// Follows the active theme; set where the MaterialApp is built.
  static bool isDark = true;

  static const double radius = 10;

  // Base surfaces
  static Color get bg =>
      isDark ? const Color(0xFF151616) : const Color(0xFFF8FAFC);
  static Color get surface =>
      isDark ? const Color(0xFF12141A) : const Color(0xFFEEF3FA);
  static Color get panel =>
      isDark ? const Color(0xFF1B1E27) : const Color(0xFFE1E8F1);
  static Color get buttonColor =>
      isDark ? const Color(0xFF1B1E27) : const Color(0xFFD8E5FF);
  static Color get border =>
      isDark ? const Color(0xFF2A2E3D) : const Color(0xFFCBD5E1);
  static Color get operatorOr => const Color(0xFF0F766E);

  // Typography
  static Color get textPrimary =>
      isDark ? const Color(0xFFC3C7D1) : const Color(0xFF0F172A);
  static Color get textBright =>
      isDark ? const Color(0xFFFFFFFF) : const Color(0xFF000000);
  static Color get textMuted =>
      isDark ? const Color(0xFF9CA3AF) : const Color(0xFF334155);

  // Accents
  static Color get operatorAnd =>
      isDark ? const Color(0xFF336DE9) : const Color(0xFF4667D1);
  static Color get selected =>
      isDark ? const Color(0xFF7C3AED) : const Color(0xFF2563EB);
  static Color get green =>
      isDark ? const Color(0xFF10B981) : const Color(0xFF065F46);
  static Color get danger =>
      isDark ? const Color(0xFFF87171) : const Color(0xFFB91C1C);
  static Color get actionAccent =>
      isDark ? const Color(0xFFD97706) : const Color(0xFF92400E);
  static Color get paramColor =>
      isDark ? const Color(0xFF0CAAD2) : const Color(0xFF0E5E73);
  static Color get equalColor =>
      isDark ? const Color(0xFFFF6E40) : const Color(0xFF9A3412);
  static Color get glass => isDark
      ? const Color(0xFF080808).withAlpha(185)
      : const Color(0xFFCDCDD3).withAlpha(140);
}

/// The Material theme for one mode, taken from [EnterpriseColors].
ThemeData ideTheme(Brightness brightness) {
  final wasDark = EnterpriseColors.isDark;
  EnterpriseColors.isDark = brightness == Brightness.dark;

  final border = BorderSide(color: EnterpriseColors.border);
  final shape = RoundedRectangleBorder(
    borderRadius: BorderRadius.circular(EnterpriseColors.radius),
  );
  final outline = OutlineInputBorder(
    borderRadius: BorderRadius.circular(EnterpriseColors.radius),
    borderSide: border,
  );
  final popup = MenuStyle(
    backgroundColor: WidgetStatePropertyAll(EnterpriseColors.surface),
    side: WidgetStatePropertyAll(border),
    shape: WidgetStatePropertyAll(shape),
  );

  final theme = ThemeData(
    brightness: brightness,
    colorScheme:
        ColorScheme.fromSeed(
          brightness: brightness,
          seedColor: EnterpriseColors.selected,
        ).copyWith(
          primary: EnterpriseColors.selected,
          onPrimary: Colors.white,
          surface: EnterpriseColors.surface,
          onSurface: EnterpriseColors.textPrimary,
          error: EnterpriseColors.danger,
          outline: EnterpriseColors.border,
        ),
    scaffoldBackgroundColor: EnterpriseColors.bg,
    dividerColor: EnterpriseColors.border,
    menuTheme: MenuThemeData(style: popup),
    popupMenuTheme: PopupMenuThemeData(
      color: EnterpriseColors.surface,
      shape: shape.copyWith(side: border),
    ),
    dialogTheme: DialogThemeData(
      backgroundColor: EnterpriseColors.surface,
      shape: shape.copyWith(side: border),
    ),
    inputDecorationTheme: InputDecorationTheme(
      border: outline,
      enabledBorder: outline,
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(shape: shape),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(shape: shape, side: border),
    ),
    progressIndicatorTheme: ProgressIndicatorThemeData(
      color: EnterpriseColors.selected,
      linearTrackColor: EnterpriseColors.panel,
    ),
  );
  EnterpriseColors.isDark = wasDark;
  return theme;
}
