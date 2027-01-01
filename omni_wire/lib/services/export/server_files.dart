import 'package:omni_wire/domain/entities/export_settings.dart';

/// The scripts and service file that install the broker on a Linux server.
// shortcut: one broker per server (a fixed service name and folder); name them
// by project when someone needs two.
class ServerFiles {
  ServerFiles(this.settings);

  final ExportSettings settings;

  static const service = 'omniwire-broker';
  static const home = '/opt/$service';

  bool get _own => settings.certificates == CertificateSource.own;
  bool get _made => settings.certificates == CertificateSource.omniwire;

  List<String> get ports => [
    for (final port in [
      settings.broker.tcpPort,
      settings.broker.mqttsPort,
      settings.broker.wsPort,
      settings.broker.wssPort,
    ])
      if (port.isNotEmpty) port,
  ];

  String _flags(String certificate, String key) => [
    for (final flag in settings.broker.flags(settings.listen)) '"$flag"',
    if (_own) ...['-cert', certificate, '-key', key],
  ].join(' ');

  /// To try the broker without installing it.
  String get runScript =>
      '#!/bin/sh\n'
      'cd "\$(dirname "\$0")" && chmod +x mqtts-broker && exec ./mqtts-broker '
      '${_flags(settings.certificatePath, settings.keyPath)}\n';

  /// systemd reads your own key as root and hands the broker a copy, so a key
  /// only root may read (Let's Encrypt) works.
  String get unit =>
      '''
[Unit]
Description=OmniWire MQTT broker
After=network-online.target
Wants=network-online.target

[Service]
User=omniwire
WorkingDirectory=$home
${_own ? 'LoadCredential=cert:${settings.certificatePath}\nLoadCredential=key:${settings.keyPath}\n' : ''}ExecStart=$home/mqtts-broker ${_flags(r'${CREDENTIALS_DIRECTORY}/cert', r'${CREDENTIALS_DIRECTORY}/key')}
Restart=always
RestartSec=2
AmbientCapabilities=CAP_NET_BIND_SERVICE
NoNewPrivileges=true
ProtectSystem=strict
ProtectHome=true
PrivateTmp=true

[Install]
WantedBy=multi-user.target
''';

  String get installScript =>
      '''
#!/bin/sh
# Installs the OmniWire broker and starts it. Run again to update it.
set -e
[ "\$(id -u)" = 0 ] || { echo "Run it with: sudo sh install.sh"; exit 1; }
command -v systemctl >/dev/null || { echo "This server has no systemd."; exit 1; }
cd "\$(dirname "\$0")"
# Unzipping leaves these readable by everyone.
chmod 600 users.json ${_made ? 'certs/server.key' : ''}
case "\$(uname -m)" in
  ${settings.cpu.unameNames}) ;;
  *) echo "This zip is for ${settings.cpu.goArch}; this server is \$(uname -m)."; exit 1 ;;
esac
${_own ? '''for file in "${settings.certificatePath}" "${settings.keyPath}"; do
  [ -f "\$file" ] || { echo "Not found: \$file"; exit 1; }
done
''' : ''}
id omniwire >/dev/null 2>&1 ||
  useradd --system --user-group --no-create-home --shell /usr/sbin/nologin omniwire
systemctl stop $service 2>/dev/null || true
install -d -m 750 -g omniwire $home
install -m 755 mqtts-broker $home/
# Kept, so the unzipped folder can be deleted.
install -m 755 uninstall.sh $home/
install -m 640 -g omniwire users.json $home/
${_made ? '''install -d -m 750 -g omniwire $home/certs
install -m 644 certs/ca.crt certs/server.crt $home/certs/
install -m 640 -g omniwire certs/server.key $home/certs/
''' : ''}install -m 644 $service.service /etc/systemd/system/
systemctl daemon-reload
systemctl enable $service
systemctl restart $service
sleep 2
systemctl is-active --quiet $service || {
  echo "The broker did not start:"
  journalctl -u $service -n 20 --no-pager
  exit 1
}
echo
echo "The broker is running and will start again after a reboot."
echo "This server's addresses: \$(hostname -I 2>/dev/null)"
echo "If a firewall is on, open TCP ports: ${ports.join(' ')}"
''';

  static const uninstallScript =
      '''
#!/bin/sh
# Stops and removes the OmniWire broker.
[ "\$(id -u)" = 0 ] || { echo "Run it with: sudo sh uninstall.sh"; exit 1; }
systemctl disable --now $service 2>/dev/null
rm -f /etc/systemd/system/$service.service
rm -rf $home
systemctl daemon-reload
echo "Removed."
''';

  String get readme {
    final broker = settings.broker;
    final plain = broker.tcpPort.isNotEmpty || broker.wsPort.isNotEmpty;
    String line(String name, String port) =>
        port.isEmpty ? '' : '  $name: $port\n';
    return '''
OmniWire broker for Linux (${settings.cpu.goArch})

Install, on the server:
  unzip <this file> && cd $service
  sudo sh install.sh

To try it without installing: sh run.sh

Ports (open them in the server's firewall):
${line('MQTT (unencrypted)', broker.tcpPort)}${line('MQTTS (board)', broker.mqttsPort)}${line('WebSocket (unencrypted)', broker.wsPort)}${line('Secure WebSocket (app)', broker.wssPort)}
${plain ? 'Unencrypted ports send passwords that others on the network can read.\n\n' : ''}${_made ? 'The certificate was made for ${settings.host}. Boards and computers need the\nproject\'s ca.crt to trust it.\n\n' : ''}${_own ? 'After your certificate is renewed: sudo systemctl restart $service\n\n' : ''}Look at it:  systemctl status $service
Its log:     journalctl -u $service -f
Remove it:   sudo sh $home/uninstall.sh

Once installed, the broker runs from $home: delete this folder and the
zip, which hold the logins${_made ? ' and the server\'s private key' : ''}.
''';
  }
}
