/// How the board reaches the Wi-Fi and the broker.
class ConnectionSettings {
  const ConnectionSettings({
    this.wifiName = '',
    this.wifiPassword = '',
    this.host = '',
    this.port = '1883',
    this.secure = false,
    this.caCertificate = '',
    this.username = '',
    this.password = '',
    this.custom = false,
  });

  /// The user's own broker details, instead of the ones OmniWire makes.
  final bool custom;

  final String wifiName;
  final String wifiPassword;
  final String host;
  final String port;

  /// MQTTS; [caCertificate] is then the PEM of the CA that signed the broker.
  final bool secure;
  final String caCertificate;
  final String username;
  final String password;

  /// What stops the board from using these settings, or null.
  String? get problem {
    final address = host.trim();
    final number = int.tryParse(port.trim());
    if (wifiName.isEmpty) return 'Enter the Wi-Fi name.';
    if (address.isEmpty) return 'Enter the server.';
    if (address.contains('://') || address.contains('/')) {
      return 'Enter only the server name or IP, without ws:// or a path.';
    }
    if (address == 'localhost' || address.startsWith('127.')) {
      return 'That address is the board itself. Use this computer\'s '
          'network address.';
    }
    if (number == null || number < 1 || number > 65535) {
      return 'The port must be a number from 1 to 65535.';
    }
    if (secure && !caCertificate.contains('BEGIN CERTIFICATE')) {
      return 'Paste the CA certificate for the encrypted connection.';
    }
    if (username.isEmpty || password.isEmpty) {
      return 'Enter the board\'s username and password.';
    }
    return null;
  }
}
