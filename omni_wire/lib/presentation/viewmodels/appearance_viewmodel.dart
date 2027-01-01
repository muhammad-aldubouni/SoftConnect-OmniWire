import 'package:state_shell/material.dart' show ThemeMode;
import 'package:flutter/foundation.dart';
import 'package:omni_wire/core/themeing/themes.dart';
import 'package:omni_wire/domain/entities/appearance_settings.dart';
import 'package:omni_wire/services/appearance/appearance_service.dart';

/// How the IDE looks, kept from one run to the next.
class AppearanceViewmodel extends ChangeNotifier {
  AppearanceViewmodel(this.service, {required this.useTheme}) {
    // An unreadable file gives the defaults, and the next change replaces it.
    final saved = service.load().data ?? const AppearanceSettings();
    _theme = saved.theme;
    _animations = saved.animations;
    EnterpriseColors.glassPanels = saved.glassPanels;
  }

  final AppearanceService service;

  /// Switches the running app to a theme.
  final void Function(ThemeMode theme) useTheme;

  late ThemeMode _theme;
  late bool _animations;

  ThemeMode get theme => _theme;
  bool get glassPanels => EnterpriseColors.glassPanels;
  bool get animations => _animations;

  /// Puts the saved theme on screen, once at startup.
  void applyTheme() => useTheme(_theme);

  void setTheme(ThemeMode theme) {
    _theme = theme;
    useTheme(theme);
    _changed();
  }

  void setGlassPanels(bool on) {
    EnterpriseColors.glassPanels = on;
    _changed();
  }

  void setAnimations(bool on) {
    _animations = on;
    _changed();
  }

  void _changed() {
    // Not saving costs only the choice at the next start.
    service.save(
      AppearanceSettings(
        theme: _theme,
        glassPanels: glassPanels,
        animations: _animations,
      ),
    );
    notifyListeners();
  }
}
