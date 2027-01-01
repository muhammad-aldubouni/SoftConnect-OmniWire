import 'package:omni_wire/domain/entities/deploy_target.dart';
import 'package:omni_wire/services/export/server_files.dart';

/// Linux with systemd.
class LinuxFiles extends ServerFiles {
  LinuxFiles(super.settings) : super.base();

  static const service = ServerFiles.service;
  static const home = '/opt/$service';
  static const _unitPath = '/etc/systemd/system/$service.service';

  @override
  Map<String, String> get files => {
    'install.sh': _install,
    'uninstall.sh': _uninstall,
    'run.sh': _run,
    '$service.service': _unit,
    'README.txt': _readme,
  };

  @override
  String get installCommand => 'sudo sh install.sh';

  @override
  String installScript(String folder) => "sh '$folder/install.sh'";

  @override
  String get statusScript =>
      '[ -f $_unitPath ] || { echo omniwire-state:missing; exit 0; }\n'
      'if systemctl is-active --quiet $service; then echo omniwire-state:running; '
      'else echo omniwire-state:stopped; fi\n'
      'journalctl -u $service -n 40 --no-pager 2>&1 || true\n';

  @override
  String controlScript(DeployAction action) => action == DeployAction.uninstall
      ? 'sh $home/uninstall.sh'
      : 'systemctl ${action.name} $service';

  /// To try the broker without installing it.
  String get _run =>
      '#!/bin/sh\n'
      'cd "\$(dirname "\$0")" && chmod +x mqtts-broker && exec ./mqtts-broker '
      '${own ? quotedArguments(settings.certificatePath, settings.keyPath) : quotedArguments()}\n';

  // systemd reads your own key as root and hands the broker a copy, so a key
  // only root may read (Let's Encrypt) works.
  String get _unit =>
      '''
[Unit]
Description=OmniWire MQTT broker
After=network-online.target
Wants=network-online.target

[Service]
User=omniwire
WorkingDirectory=$home
${own ? 'LoadCredential=cert:${settings.certificatePath}\nLoadCredential=key:${settings.keyPath}\n' : ''}ExecStart=$home/mqtts-broker ${own ? quotedArguments(r'${CREDENTIALS_DIRECTORY}/cert', r'${CREDENTIALS_DIRECTORY}/key') : quotedArguments()}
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

  String get _install =>
      '''
#!/bin/sh
# Installs the OmniWire broker and starts it. Run again to update it.
set -e
[ "\$(id -u)" = 0 ] || { echo "Run it with: sudo sh install.sh"; exit 1; }
command -v systemctl >/dev/null || { echo "This server has no systemd."; exit 1; }
cd "\$(dirname "\$0")"
# Unzipping leaves these readable by everyone.
chmod 600 users.json ${made ? 'certs/server.key' : ''}
case "\$(uname -m)" in
  ${settings.cpu.unameNames}) ;;
  *) echo "This zip is for ${settings.cpu.goArch}; this server is \$(uname -m)."; exit 1 ;;
esac
${own ? '''for file in "${settings.certificatePath}" "${settings.keyPath}"; do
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
${made ? '''install -d -m 750 -g omniwire $home/certs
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

  static const _uninstall =
      '''
#!/bin/sh
# Stops and removes the OmniWire broker.
[ "\$(id -u)" = 0 ] || { echo "Run it with: sudo sh uninstall.sh"; exit 1; }
systemctl disable --now $service 2>/dev/null
rm -f $_unitPath
rm -rf $home
systemctl daemon-reload
echo "Removed."
''';

  String get _readme => readmeText(
    system: 'Linux',
    install:
        'Install, on the server:\n'
        '  unzip <this file> && cd $service\n'
        '  sudo sh install.sh\n\n'
        'To try it without installing: sh run.sh',
    look:
        'Look at it:  systemctl status $service\n'
        'Its log:     journalctl -u $service -f',
    remove: 'sudo sh $home/uninstall.sh',
    renewal:
        'After your certificate is renewed: sudo systemctl restart $service',
  );
}
