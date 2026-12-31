import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:omni_wire/domain/entities/broker_settings.dart';
import 'package:omni_wire/services/broker/broker_service_imp.dart';

/// The real script, Go build and broker, in a temporary project.
void main() {
  test('certificates, logins, start, stop and a taken port', () async {
    final project = Directory.systemTemp.createTempSync('omni-broker-');
    addTearDown(() => project.deleteSync(recursive: true));
    final path = project.path;
    final brokers = BrokerServiceImp();
    addTearDown(brokers.stop);

    Future<int> freePort() async {
      final socket = await ServerSocket.bind('127.0.0.1', 0);
      final port = socket.port;
      await socket.close();
      return port;
    }

    final tcp = await freePort();
    final tls = await freePort();
    final settings = BrokerSettings(
      host: '192.168.1.10',
      listen: '127.0.0.1',
      tcpPort: '$tcp',
      mqttsPort: '$tls',
      wsPort: '',
    );
    expect(brokers.save(path, settings).error, isFalse);
    final script = File('$path/broker/run.sh').readAsStringSync();
    expect(script, contains(':$tls'));
    expect(script, isNot(contains(':$tcp')));

    final made = await brokers.makeCertificates(path, settings.host);
    expect(made.errorMessage, '');
    final authority = brokers.authority(path)!;
    // An update keeps the authority; a new one replaces it.
    await brokers.makeCertificates(path, 'mqtt.example.com');
    expect(brokers.authority(path), authority);
    await brokers.makeCertificates(path, settings.host, newAuthority: true);
    expect(brokers.authority(path), isNot(authority));
    expect((await brokers.makeCertificates(path, 'a b')).error, isTrue);
    // The server certificate lasts as long as asked for.
    await brokers.makeCertificates(path, settings.host, days: 30);
    Future<bool> validInDays(int days) async =>
        (await Process.run('openssl', [
          'x509', '-noout', '-checkend', '${days * 86400}', //
          '-in', '$path/broker/certs/server.crt',
        ])).exitCode ==
        0;
    expect(await validInDays(29), isTrue);
    expect(await validInDays(31), isFalse);
    expect(const BrokerSettings(certificateDays: '0').problem, isNotNull);
    expect(const BrokerSettings(certificateDays: '9999').problem, isNotNull);
    brokers.save(path, const BrokerSettings(certificateDays: '825'));
    expect(brokers.load(path).data!.certificateDays, '825');
    brokers.save(path, settings); // the free ports again

    for (final name in ['board', 'phone']) {
      final added = await brokers.addLogin(path, name, 'devices/x/#');
      expect(added.data, hasLength(64), reason: added.errorMessage);
    }
    expect((await brokers.addLogin(path, 'board', 'x/#')).error, isTrue);
    brokers.removeLogin(path, 'phone');
    expect(brokers.logins(path).data!.map((l) => l.name), ['board']);

    final started = await brokers.start(path, onExit: (_) {});
    expect(started.errorMessage, '');
    final secure = await SecureSocket.connect(
      '127.0.0.1',
      tls,
      onBadCertificate: (_) => true,
    );
    await secure.close();
    secure.destroy();
    await brokers.stop();
    expect(brokers.running, isNull);

    final taken = await ServerSocket.bind('127.0.0.1', tcp);
    addTearDown(taken.close);
    final failed = await brokers.start(path, onExit: (_) {});
    expect(failed.errorMessage, contains('address already in use'));
  }, timeout: const Timeout(Duration(minutes: 3)));
}
