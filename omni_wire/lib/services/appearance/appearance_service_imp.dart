import 'dart:convert';
import 'dart:io';

import 'package:state_shell/material.dart' show ThemeMode;
import 'package:omni_wire/core/user_config.dart';
import 'package:omni_wire/domain/entities/appearance_settings.dart';
import 'package:omni_wire/domain/entities/result.dart';
import 'package:omni_wire/services/appearance/appearance_service.dart';

class AppearanceServiceImp implements AppearanceService {
  AppearanceServiceImp([File? file])
    : file = file ?? userConfigFile('appearance.json');

  final File file;

  @override
  Result<AppearanceSettings> load() {
    try {
      if (!file.existsSync()) {
        return const Result(AppearanceSettings(), false, '');
      }
      final json = jsonDecode(file.readAsStringSync()) as Map<String, dynamic>;
      return Result(
        AppearanceSettings(
          theme:
              ThemeMode.values.asNameMap()[json['theme']] ?? ThemeMode.system,
          glassPanels: json['glassPanels'] as bool? ?? true,
          animations: json['animations'] as bool? ?? true,
        ),
        false,
        '',
      );
    } catch (error) {
      return Result(null, true, 'Could not read the appearance: $error');
    }
  }

  @override
  Result<bool> save(AppearanceSettings settings) {
    try {
      file.parent.createSync(recursive: true);
      file.writeAsStringSync(
        jsonEncode({
          'theme': settings.theme.name,
          'glassPanels': settings.glassPanels,
          'animations': settings.animations,
        }),
      );
      return const Result(true, false, '');
    } catch (error) {
      return Result(false, true, 'Could not save the appearance: $error');
    }
  }
}
