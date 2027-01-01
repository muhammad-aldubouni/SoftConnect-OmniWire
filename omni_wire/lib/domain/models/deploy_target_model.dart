import 'package:omni_wire/domain/entities/deploy_target.dart';
import 'package:omni_wire/domain/models/export_settings_model.dart';

class DeployTargetModel {
  static DeployTarget fromJson(Map<String, dynamic> json) {
    const empty = DeployTarget();
    String text(String key, String fallback) =>
        json[key] as String? ?? fallback;
    return DeployTarget(
      host: text('host', empty.host),
      port: text('port', empty.port),
      user: text('user', empty.user),
      keyPath: text('keyPath', empty.keyPath),
      fingerprint: text('fingerprint', empty.fingerprint),
      server: ExportSettingsModel.fromJson(
        json['server'] as Map<String, dynamic>? ?? const {},
      ),
    );
  }

  static Map<String, dynamic> toJson(DeployTarget target) => {
    'host': target.host,
    'port': target.port,
    'user': target.user,
    'keyPath': target.keyPath,
    'fingerprint': target.fingerprint,
    'server': ExportSettingsModel.toJson(target.server),
  };
}
