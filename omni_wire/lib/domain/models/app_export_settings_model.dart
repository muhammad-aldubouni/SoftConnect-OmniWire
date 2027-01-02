import 'package:omni_wire/domain/entities/app_export_settings.dart';

class AppExportSettingsModel {
  static AppExportSettings fromJson(Map<String, dynamic> json) =>
      AppExportSettings(
        name: json['name'] as String? ?? '',
        appId: json['appId'] as String? ?? '',
        version: json['version'] as String? ?? '1.0.0',
        build: json['build'] as String? ?? '1',
        iconPath: json['icon'] as String? ?? '',
      );

  static Map<String, dynamic> toJson(AppExportSettings settings) => {
    'name': settings.name,
    'appId': settings.appId,
    'version': settings.version,
    'build': settings.build,
    'icon': settings.iconPath,
  };
}
