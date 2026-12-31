/// How a project's broker listens. An empty port turns that listener off.
class BrokerSettings {
  const BrokerSettings({
    this.host = '',
    this.listen = '',
    this.tcpPort = '1883',
    this.mqttsPort = '',
    this.wsPort = '8083',
    this.wssPort = '',
    this.certificateDays = '3650',
  });

  /// The name or IP that clients use; the server certificate is made for it.
  final String host;

  /// The one address to listen on, or empty for all of them.
  final String listen;
  final String tcpPort;
  final String mqttsPort;
  final String wsPort;
  final String wssPort;

  /// How long a newly made server certificate stays valid. The authority that
  /// signs it lasts [maxCertificateDays].
  final String certificateDays;

  static const maxCertificateDays = 3650;

  bool get encrypted => mqttsPort.isNotEmpty || wssPort.isNotEmpty;

  static bool isAddress(String text) =>
      RegExp(r'^[A-Za-z0-9][A-Za-z0-9.:-]*$').hasMatch(text);

  /// What stops the broker from starting with these settings, or null.
  String? get problem {
    for (final address in [host, listen]) {
      if (address.isNotEmpty && !isAddress(address)) {
        return 'Enter only a name or IP, without ws:// or a path.';
      }
    }
    final ports = [
      tcpPort,
      mqttsPort,
      wsPort,
      wssPort,
    ].where((port) => port.isNotEmpty).toList();
    if (ports.isEmpty) return 'Enter at least one port.';
    for (final port in ports) {
      final number = int.tryParse(port);
      if (number == null || number < 1 || number > 65535) {
        return 'A port must be a number from 1 to 65535.';
      }
    }
    if (ports.toSet().length != ports.length) {
      return 'Each port can be used once.';
    }
    final days = int.tryParse(certificateDays);
    if (days == null || days < 1 || days > maxCertificateDays) {
      return 'A certificate can be valid for 1 to $maxCertificateDays days.';
    }
    return null;
  }

  /// The broker's flags, listening on [address].
  List<String> flags(String address) {
    final at = address.contains(':') ? '[$address]' : address;
    String on(String port) => port.isEmpty ? '' : '$at:$port';
    return [
      '-tcp', on(tcpPort), '-tls', on(mqttsPort), //
      '-ws', on(wsPort), '-wss', on(wssPort),
    ];
  }
}

/// One login of a broker and the topics it may use.
class BrokerLogin {
  const BrokerLogin(this.name, this.topics);

  final String name;
  final List<String> topics;
}
