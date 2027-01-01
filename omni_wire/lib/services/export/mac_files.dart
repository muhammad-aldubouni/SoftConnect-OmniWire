import 'package:omni_wire/domain/entities/deploy_target.dart';
import 'package:omni_wire/services/export/server_files.dart';

/// macOS, as a launchd daemon.
class MacFiles extends ServerFiles {
  MacFiles(super.settings) : super.base();

  static const _label = 'com.omniwire.broker';
  static const _home = '/usr/local/${ServerFiles.service}';
  static const _plist = '/Library/LaunchDaemons/$_label.plist';
  static const _loaded = 'launchctl print system/$_label >/dev/null 2>&1';

  // bootout returns before the job is gone, and starting it again then fails.
  static const _stop =
      'launchctl bootout system/$_label 2>/dev/null || true\n'
      'for i in 1 2 3 4 5 6 7 8 9 10; do $_loaded || break; sleep 1; done\n';

  @override
  String get installCommand => 'sudo sh install.sh';

  @override
  String installScript(String folder) => "sh '$folder/install.sh'";

  @override
  String get statusScript =>
      '[ -f $_plist ] || { echo omniwire-state:missing; exit 0; }\n'
      "if launchctl print system/$_label 2>/dev/null | grep -q 'state = running'; "
      'then echo omniwire-state:running; else echo omniwire-state:stopped; fi\n'
      'tail -n 40 $_home/broker.log 2>&1 || true\n';

  @override
  String controlScript(DeployAction action) {
    // The wait lets it come up before its status is read.
    const start = '$_loaded || launchctl bootstrap system $_plist\nsleep 2';
    return switch (action) {
      DeployAction.start => start,
      // KeepAlive would start a killed process again, so the job is unloaded.
      DeployAction.stop => _stop,
      DeployAction.restart => '$_stop$start',
      DeployAction.uninstall => 'sh $_home/uninstall.sh',
      DeployAction.check || DeployAction.deploy => throw ArgumentError(action),
    };
  }

  @override
  Map<String, String> get files => {
    'install.sh': _install,
    'uninstall.sh': _uninstall,
    '$_label.plist': _service,
    'README.txt': _readme,
  };

  // Your own certificate is copied in: the broker's account cannot read a key
  // that only root may.
  String get _service {
    final flags = own
        ? arguments('certs/server.crt', 'certs/server.key')
        : arguments();
    return '''
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
  <key>Label</key><string>$_label</string>
  <key>ProgramArguments</key>
  <array>
    <string>$_home/mqtts-broker</string>
${flags.map((flag) => '    <string>$flag</string>').join('\n')}
  </array>
  <key>WorkingDirectory</key><string>$_home</string>
  <key>UserName</key><string>nobody</string>
  <key>RunAtLoad</key><true/>
  <key>KeepAlive</key><true/>
  <key>StandardOutPath</key><string>$_home/broker.log</string>
  <key>StandardErrorPath</key><string>$_home/broker.log</string>
</dict>
</plist>
''';
  }

  String get _install =>
      '''
#!/bin/sh
# Installs the OmniWire broker and starts it. Run again to update it.
set -e
[ "\$(id -u)" = 0 ] || { echo "Run it with: sudo sh install.sh"; exit 1; }
[ "\$(uname -s)" = Darwin ] || { echo "This package is for macOS."; exit 1; }
cd "\$(dirname "\$0")"
${own ? '''for file in "${settings.certificatePath}" "${settings.keyPath}"; do
  [ -f "\$file" ] || { echo "Not found: \$file"; exit 1; }
done
''' : ''}$_stop
install -d -m 750 -g nobody $_home $_home/certs
install -m 755 mqtts-broker uninstall.sh $_home/
xattr -d com.apple.quarantine $_home/mqtts-broker 2>/dev/null || true
install -m 640 -g nobody users.json $_home/
${made ? 'install -m 640 -g nobody certs/ca.crt certs/server.crt certs/server.key $_home/certs/\n' : ''}${own ? 'install -m 640 -g nobody "${settings.certificatePath}" $_home/certs/server.crt\ninstall -m 640 -g nobody "${settings.keyPath}" $_home/certs/server.key\n' : ''}touch $_home/broker.log
chown nobody $_home/broker.log
install -m 644 $_label.plist $_plist
launchctl bootstrap system $_plist
sleep 2
launchctl print system/$_label | grep -q 'state = running' || {
  echo "The broker did not start:"
  tail -n 20 $_home/broker.log
  exit 1
}
echo "The broker is running and will start again after a reboot."
echo "If a firewall is on, allow incoming connections on ports: ${ports.join(' ')}"
''';

  static const _uninstall =
      '''
#!/bin/sh
# Stops and removes the OmniWire broker.
[ "\$(id -u)" = 0 ] || { echo "Run it with: sudo sh uninstall.sh"; exit 1; }
$_stop
rm -f $_plist
rm -rf $_home
echo "Removed."
''';

  String get _readme => readmeText(
    system: 'macOS',
    install:
        'Install, on the server:\n'
        '  unzip <this file> && cd ${ServerFiles.service}\n'
        '  sudo sh install.sh',
    look: 'Its log: $_home/broker.log',
    remove: 'sudo sh $_home/uninstall.sh',
    renewal: 'The certificate was copied in: after renewing it, install again.',
  );
}
