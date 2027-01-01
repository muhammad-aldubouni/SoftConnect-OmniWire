import 'package:omni_wire/domain/entities/export_settings.dart';

class ExportSettingsModel {
  static ExportSettings fromJson(Map<String, dynamic> json) {
    const empty = ExportSettings();
    String text(String key, String fallback) =>
        json[key] as String? ?? fallback;
    return ExportSettings(
      os: ServerOs.values.asNameMap()[json['os']] ?? empty.os,
      cpu: ServerCpu.values.asNameMap()[json['cpu']] ?? empty.cpu,
      certificates:
          CertificateSource.values.asNameMap()[json['certificates']] ??
          empty.certificates,
      host: text('host', empty.host),
      listen: text('listen', empty.listen),
      mqttsPort: text('mqttsPort', empty.mqttsPort),
      wssPort: text('wssPort', empty.wssPort),
      tcpPort: text('tcpPort', empty.tcpPort),
      wsPort: text('wsPort', empty.wsPort),
      certificateDays: text('certificateDays', empty.certificateDays),
      certificatePath: text('certificatePath', empty.certificatePath),
      keyPath: text('keyPath', empty.keyPath),
    );
  }

  static Map<String, dynamic> toJson(ExportSettings settings) => {
    'os': settings.os.name,
    'cpu': settings.cpu.name,
    'certificates': settings.certificates.name,
    'host': settings.host,
    'listen': settings.listen,
    'mqttsPort': settings.mqttsPort,
    'wssPort': settings.wssPort,
    'tcpPort': settings.tcpPort,
    'wsPort': settings.wsPort,
    'certificateDays': settings.certificateDays,
    'certificatePath': settings.certificatePath,
    'keyPath': settings.keyPath,
  };
}
