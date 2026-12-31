import 'package:google_fonts/google_fonts.dart';
import 'package:state_shell/material.dart';

abstract class EnterpriseColors {
  /// Follows the active theme; set where the MaterialApp is built.
  static bool isDark = true;

  /// Translucent panels over the background; solid ones when off.
  static bool glassPanels = true;

  static const double radius = 11;
  static const double cardRadius = 16;
  static const double panelRadius = 20;

  static Color _pick(int dark, int light) => Color(isDark ? dark : light);

  // Base surfaces
  static Color get bg => _pick(0xFF14181F, 0xFFEEF3FA);

  /// Opaque: menus, dialogs and notices.
  static Color get surface => _pick(0xFF1D232E, 0xFFFFFFFF);

  /// A panel of the layout.
  static Color get glass =>
      glassPanels ? surface.withValues(alpha: isDark ? 0.6 : 0.58) : surface;

  /// A card or block inside a panel.
  static Color get panel => _pick(0x0DD7E4FA, 0xB3FFFFFF);
  static Color get field => _pick(0x730A0D13, 0xFFFFFFFF);
  static Color get border => _pick(0x21D7E4FA, 0x2B143C78);

  /// The glows behind the panels: top left, middle, bottom right.
  static List<Color> get glows => isDark
      ? const [Color(0x8C22354F), Color(0x552A4061), Color(0xFF222D42)]
      : const [Color(0x8CB4D4F6), Color(0x55C4DBF8), Color(0xFFCBDBF3)];

  // Typography
  static Color get textPrimary => _pick(0xFFE7EBF2, 0xFF0F1D36);
  static Color get textBright => textPrimary;
  static Color get textMuted => _pick(0xFFA6AFBD, 0xFF42526D);

  // Accents
  static Color get selected => _pick(0xFF779CF6, 0xFF4B5FD5);
  static Color get onSelected => _pick(0xFF06223D, 0xFFFFFFFF);
  static Color get when => _pick(0xFF7CB8FF, 0xFF0B55A8);
  static Color get andLine => _pick(0xFF7AC2F8, 0xFF2F86CF);
  static Color get orLine => _pick(0xFF4FD8C4, 0xFF0F766E);
  static Color get operatorOr => const Color(0xFF0F766E);
  static Color get green => _pick(0xFF4ADE9C, 0xFF08704A);
  static Color get danger => _pick(0xFFF87171, 0xFFB91C1C);
  static Color get actionAccent => _pick(0xFFFBBF4D, 0xFF9A5200);
  static Color get paramColor => _pick(0xFF5FD4EE, 0xFF0A6580);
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

  final base = ThemeData(
    brightness: brightness,
    colorScheme:
        ColorScheme.fromSeed(
          brightness: brightness,
          seedColor: EnterpriseColors.selected,
        ).copyWith(
          primary: EnterpriseColors.selected,
          onPrimary: EnterpriseColors.onSelected,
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
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(EnterpriseColors.panelRadius),
        side: border,
      ),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: EnterpriseColors.field,
      border: outline,
      enabledBorder: outline,
      focusedBorder: outline.copyWith(
        borderSide: BorderSide(color: EnterpriseColors.selected, width: 2),
      ),
    ),
    elevatedButtonTheme: ElevatedButtonThemeData(
      style: ElevatedButton.styleFrom(shape: shape),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(shape: shape),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        shape: shape,
        side: border,
        backgroundColor: EnterpriseColors.field,
        foregroundColor: EnterpriseColors.textBright,
      ),
    ),
    chipTheme: ChipThemeData(
      shape: shape,
      side: border,
      backgroundColor: EnterpriseColors.field,
    ),
    progressIndicatorTheme: ProgressIndicatorThemeData(
      color: EnterpriseColors.selected,
      linearTrackColor: EnterpriseColors.border,
    ),
  );
  final theme = base.copyWith(
    textTheme: GoogleFonts.manropeTextTheme(base.textTheme),
  );
  EnterpriseColors.isDark = wasDark;
  return theme;
}
