import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:omni_wire/domain/entities/deploy_target.dart';
import 'package:omni_wire/domain/entities/export_settings.dart';
import 'package:omni_wire/domain/entities/result.dart';
import 'package:omni_wire/services/deploy/deploy_service_imp.dart';
import 'package:omni_wire/services/deploy/remote_shell.dart';
import 'package:omni_wire/services/export/export_service_imp.dart';

class _Server implements RemoteShell {
  _Server(this.answer);

  final RemoteOutput Function(String command) answer;
  final commands = <String>[];
  final inputs = <String?>[];
  String? uploaded;

  @override
  Future<RemoteOutput> run(String command, {String? input}) async {
    commands.add(command);
    inputs.add(input);
    return answer(command);
  }

  @override
  Future<void> upload(String directory, Map<String, List<int>> files) async =>
      uploaded = directory;

  @override
  void close() {}
}

class _Bundles extends ExportServiceImp {
  ExportSettings? asked;

  @override
  Future<Result<Map<String, List<int>>>> bundle(
    String projectDirectory,
    ExportSettings settings,
  ) async {
    asked = settings;
    return const Result({}, false, '');
  }
}

/// With the kind of warning real servers add.
RemoteOutput _ok(String output) =>
    (code: 0, output: output, errors: 'sudo: unable to resolve host vps\n');

/// What is sent to Windows is base64 of UTF-16.
String _script(String command) {
  final bytes = base64Decode(command.split(' ').last);
  return String.fromCharCodes([
    for (var i = 0; i < bytes.length; i += 2) bytes[i] | bytes[i + 1] << 8,
  ]);
}

void main() {
  late Directory project;
  const target = DeployTarget(
    host: '203.0.113.10',
    user: 'admin',
    fingerprint: 'accepted',
  );
  const secrets = SshSecrets(password: "s3cret'pw");

  setUp(() => project = Directory.systemTemp.createTempSync('omni-deploy-'));
  tearDown(() => project.deleteSync(recursive: true));

  RemoteOutput linux(String command) {
    if (command.startsWith('echo')) {
      return _ok('Welcome\nomniwire-system:Linux:aarch64\n');
    }
    if (command == 'id -u') return _ok('1000\n');
    if (command == 'sudo -n true') {
      return (code: 1, output: '', errors: 'password needed');
    }
    if (command.contains('omniwire-state')) {
      return _ok('Welcome\nomniwire-state:running\nlog line\n');
    }
    return _ok('');
  }

  test('deploys to what it finds, the password only in sudo input', () async {
    final server = _Server(linux);
    final bundles = _Bundles();
    final service = DeployServiceImp(bundles, connect: (_, _) async => server);

    final done = await service.perform(
      project.path,
      target,
      secrets,
      DeployAction.deploy,
    );

    expect(done.errorMessage, '');
    expect(done.data!.state, BrokerState.running);
    expect(done.data!.log, 'log line');
    expect(bundles.asked!.cpu, ServerCpu.arm64);
    expect(bundles.asked!.host, target.host);
    expect(server.commands.join(), isNot(contains('s3cret')));
    expect(server.inputs, contains("s3cret'pw\n"));
    expect(server.commands, contains("rm -rf '${server.uploaded}'"));

    service.save(project.path, target);
    expect(
      File('${project.path}/deploy.json').readAsStringSync(),
      isNot(contains('s3cret')),
    );
    expect(service.load(project.path).data!.fingerprint, 'accepted');
  });

  test('a failed install still removes the upload', () async {
    final server = _Server(
      (command) => command.contains('/install.sh')
          ? (code: 1, output: 'no systemd', errors: '')
          : linux(command),
    );
    final done = await DeployServiceImp(
      _Bundles(),
      connect: (_, _) async => server,
    ).perform(project.path, target, secrets, DeployAction.deploy);

    expect(done.errorMessage, contains('no systemd'));
    expect(server.commands.last, "rm -rf '${server.uploaded}'");
  });

  test('Windows is found and spoken to in PowerShell', () async {
    final server = _Server((command) {
      // As cmd answers: the line comes back unexpanded.
      if (command.startsWith('echo')) {
        return _ok('"omniwire-system:\$(uname -s):\$(uname -m)"\r\n');
      }
      final script = _script(command);
      if (script.contains('PROCESSOR_ARCHITECTURE')) return _ok('AMD64\r\n');
      return _ok('omniwire-state:stopped\r\n');
    });
    final done = await DeployServiceImp(
      _Bundles(),
      connect: (_, _) async => server,
    ).perform(project.path, target, secrets, DeployAction.restart);

    expect(done.errorMessage, '');
    expect(done.data!.system, 'Windows, amd64');
    expect(done.data!.state, BrokerState.stopped);
    expect(
      server.commands.map((c) => c.startsWith('echo') ? c : _script(c)),
      contains(contains('Start-ScheduledTask')),
    );
  });

  test('no status is an error, not "not installed"', () async {
    final server = _Server(
      (command) =>
          command.contains('omniwire-state') ||
              command.contains('omniwire-state')
          ? _ok('something else\n')
          : linux(command),
    );
    final done = await DeployServiceImp(
      _Bundles(),
      connect: (_, _) async => server,
    ).perform(project.path, target, secrets, DeployAction.check);
    expect(done.errorMessage, contains('no status'));
  });

  test('a failed cleanup keeps the first error and says so', () async {
    final server = _Server((command) {
      if (command.contains('/install.sh')) {
        return (code: 1, output: 'no systemd', errors: '');
      }
      if (command.startsWith('rm ')) throw const SocketException('gone');
      return linux(command);
    });
    final done = await DeployServiceImp(
      _Bundles(),
      connect: (_, _) async => server,
    ).perform(project.path, target, secrets, DeployAction.deploy);
    expect(done.errorMessage, contains('no systemd'));
    expect(done.errorMessage, contains('delete it'));
  });

  test('an unknown server is asked about, a changed one refused', () async {
    final service = DeployServiceImp(
      _Bundles(),
      connect: (_, _) async => throw const UnknownServer('ssh-ed25519 MD5:ab'),
    );
    final first = await service.perform(
      project.path,
      target.trusting(''),
      secrets,
      DeployAction.check,
    );
    expect(first.data!.unknownFingerprint, 'ssh-ed25519 MD5:ab');

    final changed = await service.perform(
      project.path,
      target,
      secrets,
      DeployAction.deploy,
    );
    expect(changed.error, isTrue);
    expect(changed.errorMessage, contains('identity changed'));
  });
}
