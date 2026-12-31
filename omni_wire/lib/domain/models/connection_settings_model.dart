import 'package:omni_wire/domain/entities/connection_settings.dart';

class ConnectionSettingsModel {
  static ConnectionSettings fromJson(Map<String, dynamic> json) {
    const empty = ConnectionSettings();
    String text(String key, String fallback) =>
        json[key] as String? ?? fallback;
    return ConnectionSettings(
      wifiName: text('wifi_name', empty.wifiName),
      wifiPassword: text('wifi_password', empty.wifiPassword),
      host: text('host', empty.host),
      port: text('port', empty.port),
      secure: json['secure'] as bool? ?? empty.secure,
      caCertificate: text('ca_certificate', empty.caCertificate),
      username: text('username', empty.username),
      password: text('password', empty.password),
      // A file saved with a login of its own, before there was a choice.
      custom: json['custom'] as bool? ?? text('username', '').isNotEmpty,
    );
  }

  static Map<String, dynamic> toJson(ConnectionSettings settings) => {
    'wifi_name': settings.wifiName,
    'wifi_password': settings.wifiPassword,
    'host': settings.host,
    'port': settings.port,
    'secure': settings.secure,
    'ca_certificate': settings.caCertificate,
    'username': settings.username,
    'password': settings.password,
    'custom': settings.custom,
  };
}
