import 'package:flutter/foundation.dart';
import 'package:omni_wire/core/themeing/themes.dart';

/// How the IDE looks. Light or dark is the app's own theme mode.
// shortcut: forgotten on exit, save to a settings file when users ask.
class AppearanceViewmodel extends ChangeNotifier {
  bool get glassPanels => EnterpriseColors.glassPanels;
  bool _animations = true;
  bool get animations => _animations;

  void setGlassPanels(bool on) {
    EnterpriseColors.glassPanels = on;
    notifyListeners();
  }

  void setAnimations(bool on) {
    _animations = on;
    notifyListeners();
  }
}
