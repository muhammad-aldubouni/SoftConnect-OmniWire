import 'package:state_shell/material.dart' show ThemeMode;

/// How the IDE looks.
class AppearanceSettings {
  const AppearanceSettings({
    this.theme = ThemeMode.system,
    this.glassPanels = true,
    this.animations = true,
  });

  final ThemeMode theme;
  final bool glassPanels;
  final bool animations;
}
