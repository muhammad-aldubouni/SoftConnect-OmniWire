import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:omni_wire/services/app_previewer/app_preview_project_config.dart';
import 'package:omni_wire/services/app_project/app_project_service_imp.dart';
import 'package:omni_wire/services/broker/broker_service_imp.dart';
import 'package:omni_wire/services/provision/provision_service_imp.dart';

/// The real broker, in a temporary project with a bare app.
void main() {
  test('logins are made once, shared with the app, and it connects', () async {
    final project = Directory.systemTemp.createTempSync('omni-auto-');
    addTearDown(() => project.deleteSync(recursive: true));
    final app = '${project.path}/demo';
    Directory('$app/assets').createSync(recursive: true);
    File('$app/pubspec.yaml').createSync();
    final screen = File('$app/assets/screen.json')
      ..writeAsStringSync('{"device":"demo","rooms":[]}');

    final brokers = BrokerServiceImp();
    addTearDown(brokers.stop);
    final apps = AppProjectServiceImp(AppPreviewProjectConfig());
    final service = ProvisionServiceImp(
      brokers,
      apps,
      addresses: () async => ['127.0.0.1'],
    );

    final both = await Future.wait([
      service.ensureReady(project.path),
      service.ensureReady(project.path),
    ]);
    expect(both.first.errorMessage, '');
    final board = both.first.data!;
    expect(both.last.data!.password, board.password);
    expect(board.problem, 'Enter the Wi-Fi name.');
    expect(brokers.running, project.path);
    expect(
      File('${project.path}/logins.json').statSync().modeString(),
      'rw-------',
    );

    Map login() => (jsonDecode(screen.readAsStringSync()) as Map)['login'];
    expect(login()['username'], 'omniwire_app');
    apps.writeScreen(app, []); // a design change keeps it
    expect(login()['username'], 'omniwire_app');
    final socket = await WebSocket.connect(
      login()['address'] as String,
      protocols: ['mqtt'],
    );
    await socket.close();

    // A user's own login stays; a lost password is made again.
    await brokers.addLogin(project.path, 'mine', 'devices/demo/#');
    File('${project.path}/logins.json').deleteSync();
    final again = await service.ensureReady(project.path);
    expect(again.errorMessage, '');
    expect(again.data!.password, isNot(board.password));
    expect(
      brokers.logins(project.path).data!.map((l) => l.name),
      containsAll(['mine', 'omniwire_board', 'omniwire_app']),
    );

    // Stopped by the user, it stays stopped.
    service.pause(project.path);
    await brokers.stop();
    await service.ensureReady(project.path);
    expect(brokers.running, isNull);
  }, timeout: const Timeout(Duration(minutes: 3)));
}
