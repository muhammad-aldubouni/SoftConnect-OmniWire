import 'package:omni_wire/domain/entities/broker_settings.dart';

/// The processors a server may have.
enum ServerCpu {
  x64('x86-64 (Intel or AMD)', 'amd64', 'x86_64'),
  arm64(
    'ARM64 (Apple silicon, Raspberry Pi 4 and 5)',
    'arm64',
    'aarch64|arm64',
  ),
  arm('ARM 32-bit (older Raspberry Pi)', 'arm', 'armv6l|armv7l|armv8l|aarch64');

  const ServerCpu(this.label, this.goArch, this.unameNames);

  final String label;
  final String goArch;

  /// What `uname -m` says on such a server, as a shell pattern.
  final String unameNames;
}

enum ServerOs {
  linux('Linux', 'linux', [ServerCpu.x64, ServerCpu.arm64, ServerCpu.arm]),
  windows('Windows', 'windows', [ServerCpu.x64, ServerCpu.arm64]),
  mac('macOS', 'darwin', [ServerCpu.arm64, ServerCpu.x64]);

  const ServerOs(this.label, this.goOs, this.cpus);

  final String label;
  final String goOs;
  final List<ServerCpu> cpus;
}

enum CertificateSource {
  omniwire("OmniWire's (signed by this project)"),
  own('My own, already on the server'),
  none('None (unencrypted MQTT)');

  const CertificateSource(this.label);

  final String label;
}

/// The choices for a broker packed for a server. An empty port is off.
class ExportSettings {
  const ExportSettings({
    this.os = ServerOs.linux,
    this.cpu = ServerCpu.x64,
    this.certificates = CertificateSource.omniwire,
    this.host = '',
    this.listen = '',
    this.mqttsPort = '8883',
    this.wssPort = '8884',
    this.tcpPort = '',
    this.wsPort = '',
    this.certificateDays = '825',
    this.certificatePath = '',
    this.keyPath = '',
  });

  final ServerOs os;
  final ServerCpu cpu;
  final CertificateSource certificates;

  /// The server's name or IP; OmniWire's certificate is made for it.
  final String host;
  final String listen;
  final String mqttsPort;
  final String wssPort;
  final String tcpPort;
  final String wsPort;
  final String certificateDays;

  /// Where your own certificate chain and key are on the server.
  final String certificatePath;
  final String keyPath;

  bool get encrypts => certificates != CertificateSource.none;

  /// The same choices as the broker takes them.
  BrokerSettings get broker => BrokerSettings(
    host: host,
    listen: listen,
    tcpPort: tcpPort,
    mqttsPort: encrypts ? mqttsPort : '',
    wsPort: wsPort,
    wssPort: encrypts ? wssPort : '',
    certificateDays: certificates == CertificateSource.omniwire
        ? certificateDays
        : '${BrokerSettings.maxCertificateDays}',
  );

  // Goes into a service file and a script, so nothing that needs quoting.
  static final _path = RegExp(r'^/[A-Za-z0-9._/@+-]+$');
  static final _windowsPath = RegExp(r'^[A-Za-z]:\\[A-Za-z0-9 ._()\\+-]+$');

  /// What stops the export, or null.
  String? get problem {
    if (!os.cpus.contains(cpu)) return 'Choose a processor ${os.label} has.';
    if (broker.problem case final problem?) return problem;
    if (encrypts && !broker.encrypted) {
      return 'Enter a secure port, or choose no certificates.';
    }
    if (certificates == CertificateSource.omniwire && host.isEmpty) {
      return "Enter the server's name or IP: the certificate is made for it.";
    }
    if (certificates == CertificateSource.own) {
      final path = os == ServerOs.windows ? _windowsPath : _path;
      if (!path.hasMatch(certificatePath) || !path.hasMatch(keyPath)) {
        return os == ServerOs.windows
            ? r'Enter the full paths of the certificate and key on the server, '
                  r'like C:\certs\key.pem.'
            : 'Enter the full paths of the certificate and the key on the '
                  'server, without spaces.';
      }
    }
    return null;
  }
}
