import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:omni_wire/domain/entities/export_settings.dart';
import 'package:omni_wire/services/broker/broker_service_imp.dart';
import 'package:omni_wire/services/export/export_service_imp.dart';

Future<int> _freePort() async {
  final socket = await ServerSocket.bind('127.0.0.1', 0);
  final port = socket.port;
  await socket.close();
  return port;
}

void main() {
  late Directory temporary;
  late String project;
  final exporter = ExportServiceImp();

  setUp(() async {
    temporary = Directory.systemTemp.createTempSync('omni-export-test-');
    project = '${temporary.path}/shop';
    Directory(project).createSync();
    await BrokerServiceImp().addLogin(project, 'board', 'devices/shop/#');
  });

  tearDown(() => temporary.deleteSync(recursive: true));

  /// Exports, unzips with the system's unzip, and returns the folder.
  Future<String> unpack(ExportSettings settings) async {
    final made = await exporter.exportZip(project, settings, temporary.path);
    expect(made.errorMessage, '');
    final out = temporary.createTempSync('unzipped-').path;
    expect(
      (await Process.run('unzip', ['-q', made.data!, '-d', out])).exitCode,
      0,
    );
    return '$out/omniwire-broker';
  }

  test(
    'the zip installs a broker that serves the exported certificate',
    () async {
      final settings = ExportSettings(
        host: 'mqtt.example.com',
        listen: '127.0.0.1',
        mqttsPort: '${await _freePort()}',
        wssPort: '${await _freePort()}',
      );
      final folder = await unpack(settings);

      expect(File('$folder/certs/server.key').existsSync(), isTrue);
      // The authority's key stays here, and is kept for the next time.
      expect(File('$folder/certs/ca.key').existsSync(), isFalse);
      expect(File('$project/broker/certs/ca.key').existsSync(), isTrue);
      expect(File('$project/broker/certs/server.crt').existsSync(), isFalse);
      final ca = File('$folder/certs/ca.crt').readAsStringSync();
      expect(File('$project/broker/certs/ca.crt').readAsStringSync(), ca);

      for (final script in ['install.sh', 'uninstall.sh', 'run.sh']) {
        expect(
          (await Process.run('sh', ['-n', '$folder/$script'])).exitCode,
          0,
        );
      }
      final broker = await Process.start('sh', ['$folder/run.sh']);
      addTearDown(broker.kill);
      await broker.stdout.transform(utf8.decoder).first;
      // Checked as a board would: this authority, and the server's own name.
      // The port opens a moment after the first line, longer on a busy machine.
      Socket? socket;
      for (var tries = 0; socket == null; tries++) {
        try {
          socket = await Socket.connect(
            '127.0.0.1',
            int.parse(settings.mqttsPort),
          );
        } on SocketException {
          if (tries == 100) rethrow;
          await Future<void>.delayed(const Duration(milliseconds: 100));
        }
      }
      final secure = await SecureSocket.secure(
        socket,
        host: 'mqtt.example.com',
        context: SecurityContext()
          ..setTrustedCertificatesBytes(utf8.encode(ca)),
      );
      await secure.close();
      secure.destroy();
    },
    timeout: const Timeout(Duration(minutes: 3)),
  );

  test('own certificates and another processor', () async {
    const settings = ExportSettings(
      cpu: ServerCpu.arm64,
      certificates: CertificateSource.own,
      certificatePath: '/etc/ssl/fullchain.pem',
      keyPath: '/etc/ssl/private/key.pem',
    );
    final folder = await unpack(settings);
    expect(Directory('$folder/certs').existsSync(), isFalse);
    final unit = File('$folder/omniwire-broker.service').readAsStringSync();
    expect(unit, contains('LoadCredential=key:/etc/ssl/private/key.pem'));
    expect(unit, contains(r'"-key" "${CREDENTIALS_DIRECTORY}/key"'));
    final header = File('$folder/mqtts-broker').readAsBytesSync();
    expect(header[18], 0xB7); // an ARM64 program
  }, timeout: const Timeout(Duration(minutes: 3)));

  test('Windows and macOS get their own programs and installers', () async {
    final windows = await exporter.bundle(
      project,
      const ExportSettings(
        os: ServerOs.windows,
        certificates: CertificateSource.own,
        certificatePath: r'C:\My Certs\chain.pem',
        keyPath: r'C:\My Certs\key.pem',
      ),
    );
    expect(windows.errorMessage, '');
    expect(
      windows.data!.keys,
      containsAll(['mqtts-broker.exe', 'install.ps1', 'service.bat']),
    );
    expect(windows.data!['mqtts-broker.exe']!.take(2), 'MZ'.codeUnits);
    final install = utf8.decode(windows.data!['install.ps1']!);
    expect(install, contains(r"-LiteralPath 'C:\My Certs\key.pem'"));
    // Protected before anything secret is copied in.
    expect(
      install.indexOf('icacls'),
      lessThan(install.indexOf('Copy-Item mqtts-broker.exe')),
    );

    final mac = await exporter.bundle(
      project,
      const ExportSettings(
        os: ServerOs.mac,
        cpu: ServerCpu.arm64,
        host: 'mac.local',
      ),
    );
    expect(mac.errorMessage, '');
    expect(mac.data!['mqtts-broker']!.take(4), [0xCF, 0xFA, 0xED, 0xFE]);
    expect(mac.data!.keys, contains('certs/server.key'));
    final folder = temporary.createTempSync('mac-').path;
    for (final name in [
      'install.sh',
      'uninstall.sh',
      'com.omniwire.broker.plist',
    ]) {
      File('$folder/$name').writeAsBytesSync(mac.data![name]!);
    }
    for (final script in ['install.sh', 'uninstall.sh']) {
      expect((await Process.run('sh', ['-n', '$folder/$script'])).exitCode, 0);
    }
    final plist = await Process.run('python3', [
      '-I',
      '-c',
      'import plistlib,sys;'
          'print(plistlib.load(open(sys.argv[1],"rb"))["ProgramArguments"][0])',
      '$folder/com.omniwire.broker.plist',
    ]);
    expect(plist.stdout, contains('/usr/local/omniwire-broker/mqtts-broker'));
  }, timeout: const Timeout(Duration(minutes: 5)));

  test('what cannot work is refused, and choices are kept', () async {
    String? problem(ExportSettings settings) => settings.problem;
    expect(problem(const ExportSettings()), contains('name or IP'));
    expect(
      problem(const ExportSettings(host: 'a.com', mqttsPort: '', wssPort: '')),
      isNotNull,
    );
    expect(
      problem(
        const ExportSettings(
          certificates: CertificateSource.own,
          certificatePath: '/a b',
          keyPath: '/k',
        ),
      ),
      isNotNull,
    );
    expect(
      problem(
        const ExportSettings(
          certificates: CertificateSource.none,
          tcpPort: '1883',
        ),
      ),
      isNull,
    );
    File('$project/broker/users.json').deleteSync();
    final refused = await exporter.exportZip(
      project,
      const ExportSettings(host: 'a.com'),
      temporary.path,
    );
    expect(refused.errorMessage, contains('login'));

    exporter.save(project, const ExportSettings(cpu: ServerCpu.arm, host: 'x'));
    expect(exporter.load(project).data!.cpu, ServerCpu.arm);
    expect(exporter.load(project).data!.host, 'x');
  });
}
