import 'package:omni_wire/domain/entities/deploy_target.dart';
import 'package:omni_wire/domain/entities/export_settings.dart';
import 'package:omni_wire/services/export/linux_files.dart';
import 'package:omni_wire/services/export/mac_files.dart';
import 'package:omni_wire/services/export/windows_files.dart';

/// The scripts that install and run the broker on a server, one set per system.
// shortcut: one broker per server (a fixed service name and folder); name them
// by project when someone needs two.
abstract class ServerFiles {
  ServerFiles.base(this.settings);

  factory ServerFiles(ExportSettings settings) => switch (settings.os) {
    ServerOs.linux => LinuxFiles(settings),
    ServerOs.windows => WindowsFiles(settings),
    ServerOs.mac => MacFiles(settings),
  };

  final ExportSettings settings;

  static const service = 'omniwire-broker';

  /// The program's name on this system.
  String get program => 'mqtts-broker';

  /// The text files to put next to the program, by name.
  Map<String, String> get files;

  /// What the user types to install from the zip.
  String get installCommand;

  /// Installs from the uploaded [folder]; run with full rights.
  String installScript(String folder);

  /// Prints `missing`, `running` or `stopped`, then the end of the log.
  String get statusScript;

  /// Starts, stops, restarts or removes the installed broker.
  String controlScript(DeployAction action);

  bool get own => settings.certificates == CertificateSource.own;
  bool get made => settings.certificates == CertificateSource.omniwire;

  List<String> get ports => [
    for (final port in [
      settings.broker.tcpPort,
      settings.broker.mqttsPort,
      settings.broker.wsPort,
      settings.broker.wssPort,
    ])
      if (port.isNotEmpty) port,
  ];

  List<String> arguments([String? certificate, String? key]) => [
    ...settings.broker.flags(settings.listen),
    if (certificate != null) ...['-cert', certificate, '-key', key!],
  ];

  String quotedArguments([String? certificate, String? key]) =>
      arguments(certificate, key).map((flag) => '"$flag"').join(' ');

  String readmeText({
    required String system,
    required String install,
    required String look,
    required String remove,
    required String renewal,
  }) {
    final broker = settings.broker;
    final plain = broker.tcpPort.isNotEmpty || broker.wsPort.isNotEmpty;
    String line(String name, String port) =>
        port.isEmpty ? '' : '  $name: $port\n';
    return '''
OmniWire broker for $system (${settings.cpu.goArch})

$install

Ports (open them in the server's firewall):
${line('MQTT (unencrypted)', broker.tcpPort)}${line('MQTTS (board)', broker.mqttsPort)}${line('WebSocket (unencrypted)', broker.wsPort)}${line('Secure WebSocket (app)', broker.wssPort)}
${plain ? 'Unencrypted ports send passwords that others on the network can read.\n\n' : ''}${made ? 'The certificate was made for ${settings.host}. Boards and computers need the\nproject\'s ca.crt to trust it.\n\n' : ''}${own ? '$renewal\n\n' : ''}$look
Remove it: $remove

Once installed, delete this folder and the zip, which hold the logins${made ? '\nand the server\'s private key' : ''}.
''';
  }
}
