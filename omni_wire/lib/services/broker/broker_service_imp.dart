import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:omni_wire/domain/entities/broker_settings.dart';
import 'package:omni_wire/domain/entities/result.dart';
import 'package:omni_wire/services/broker/broker_service.dart';
import 'package:omni_wire/services/toolchain/toolchain.dart';

class BrokerServiceImp implements BrokerService {
  BrokerServiceImp({String? source, String? go})
    : source =
          source ??
          Platform.environment['OMNIWIRE_BROKER_SOURCE'] ??
          '../borker',
      _go = go ?? Platform.environment['OMNIWIRE_GO_EXECUTABLE'];

  /// The broker's Go code, shared by every project.
  final String source;
  final String? _go;
  String get go => _go ?? Toolchain.instance.go;

  Process? _process;
  String? _running;
  bool _starting = false;
  Future<void> _stopping = Future.value();

  @override
  String? get running => _running;

  Directory _folder(String project) =>
      Directory('${Directory(project).absolute.path}/broker');

  File _file(String project, String name) =>
      File('${_folder(project).path}/$name');

  Directory _create(String project) {
    final folder = _folder(project)..createSync(recursive: true);
    // It holds private keys and password hashes.
    if (!Platform.isWindows) Process.runSync('chmod', ['700', folder.path]);
    return folder;
  }

  Map<String, dynamic> _json(File file) => file.existsSync()
      ? jsonDecode(file.readAsStringSync()) as Map<String, dynamic>
      : {};

  @override
  Result<BrokerSettings> load(String projectDirectory) {
    try {
      final json = _json(_file(projectDirectory, 'broker.json'));
      const fresh = BrokerSettings();
      String read(String key, String other) => json[key] as String? ?? other;
      return Result(
        BrokerSettings(
          host: read('host', fresh.host),
          listen: read('listen', fresh.listen),
          tcpPort: read('tcpPort', fresh.tcpPort),
          mqttsPort: read('mqttsPort', fresh.mqttsPort),
          wsPort: read('wsPort', fresh.wsPort),
          wssPort: read('wssPort', fresh.wssPort),
          certificateDays: read('certificateDays', fresh.certificateDays),
        ),
        false,
        '',
      );
    } catch (error) {
      return Result(null, true, 'Could not read the broker settings: $error');
    }
  }

  @override
  Result<bool> save(String projectDirectory, BrokerSettings settings) {
    try {
      _create(projectDirectory);
      _file(projectDirectory, 'broker.json').writeAsStringSync(
        jsonEncode({
          'host': settings.host,
          'listen': settings.listen,
          'tcpPort': settings.tcpPort,
          'mqttsPort': settings.mqttsPort,
          'wsPort': settings.wsPort,
          'wssPort': settings.wssPort,
          'certificateDays': settings.certificateDays,
        }),
      );
      _writeRunScript(projectDirectory, settings);
      return const Result(true, false, '');
    } catch (error) {
      return Result(false, true, 'Could not save the broker settings: $error');
    }
  }

  /// For a server: every address, and only the encrypted ports, because the
  /// others send passwords as plain text.
  void _writeRunScript(String project, BrokerSettings settings) {
    final script = _file(project, 'run.sh');
    if (!settings.encrypted || settings.problem != null) {
      if (script.existsSync()) script.deleteSync();
      return;
    }
    final flags = BrokerSettings(
      tcpPort: '',
      wsPort: '',
      mqttsPort: settings.mqttsPort,
      wssPort: settings.wssPort,
    ).flags('');
    script.writeAsStringSync(
      '#!/bin/sh\ncd "\$(dirname "\$0")" && exec ./mqtts-broker '
      '${flags.map((flag) => "'$flag'").join(' ')}\n',
    );
    if (!Platform.isWindows) Process.runSync('chmod', ['700', script.path]);
  }

  @override
  Result<List<BrokerLogin>> logins(String projectDirectory) {
    try {
      final users = _json(_file(projectDirectory, 'users.json'));
      return Result(
        [
          for (final MapEntry(:key, :value) in users.entries)
            BrokerLogin(
              key,
              [...(value as Map<String, dynamic>)['topics'] as List<dynamic>]
                  .cast<String>(),
            ),
        ],
        false,
        '',
      );
    } catch (error) {
      return Result(null, true, 'Could not read the logins: $error');
    }
  }

  @override
  Future<Result<String>> addLogin(
    String projectDirectory,
    String name,
    String topics,
  ) async {
    try {
      final binary = await _build(projectDirectory);
      // The broker makes the password, so it hashes it the way it checks it.
      final added = await Process.run(binary, [
        '-add-user',
        name,
        '-topics',
        topics,
      ], workingDirectory: _folder(projectDirectory).path);
      final password = RegExp(r'password: (\S+)')
          .firstMatch('${added.stdout}')
          ?.group(1);
      if (added.exitCode != 0 || password == null) {
        return Result(null, true, '${added.stdout}${added.stderr}'.trim());
      }
      return Result(password, false, '');
    } catch (error) {
      return Result(null, true, 'Could not add the login: $error');
    }
  }

  @override
  Result<bool> removeLogin(String projectDirectory, String name) {
    try {
      final file = _file(projectDirectory, 'users.json');
      final users = _json(file)..remove(name);
      file.writeAsStringSync(jsonEncode(users));
      return const Result(true, false, '');
    } catch (error) {
      return Result(false, true, 'Could not remove the login: $error');
    }
  }

  @override
  String? authority(String projectDirectory) {
    final file = _file(projectDirectory, 'certs/ca.crt');
    return file.existsSync() ? file.readAsStringSync().trim() : null;
  }

  @override
  Future<Result<bool>> makeCertificates(
    String projectDirectory,
    String host, {
    bool newAuthority = false,
    int days = BrokerSettings.maxCertificateDays,
  }) async {
    // The host goes into the certificate as it is.
    if (!BrokerSettings.isAddress(host)) {
      return const Result(false, true, 'Enter the server name or IP first.');
    }
    try {
      final folder = _create(projectDirectory);
      final certs = Directory('${folder.path}/certs');
      // Kept aside, not deleted: boards in use still trust it.
      if (newAuthority && certs.existsSync()) {
        certs.renameSync(
          '${certs.path}.old-${DateTime.now().millisecondsSinceEpoch}',
        );
      }
      final made = await Process.run(
        Toolchain.instance.require(go),
        ['run', './gencerts', host, '$days', certs.absolute.path],
        workingDirectory: Directory(source).absolute.path,
        environment: Toolchain.instance.environment,
      );
      if (made.exitCode != 0) {
        return Result(
          false,
          true,
          'Could not make them: ${made.stderr}'.trim(),
        );
      }
      return const Result(true, false, '');
    } catch (error) {
      return Result(false, true, 'Could not make the certificates: $error');
    }
  }

  /// The project's own copy of the broker, rebuilt when the code has changed.
  Future<String> _build(String project) async {
    final binary =
        '${_create(project).path}/mqtts-broker'
        '${Platform.isWindows ? '.exe' : ''}';
    final built = await Process.run(
      Toolchain.instance.require(go),
      ['build', '-o', binary, '.'],
      workingDirectory: Directory(source).absolute.path,
      environment: Toolchain.instance.environment,
    );
    if (built.exitCode != 0) {
      throw StateError('go build failed: ${built.stderr}');
    }
    return binary;
  }

  /// Stops a broker left over from an OmniWire that was killed.
  // shortcut: Linux only (/proc), extend when OmniWire ships elsewhere.
  Future<void> _stopLeftover(String project) async {
    final file = _file(project, 'broker.pid');
    if (!file.existsSync()) return;
    final pid = int.tryParse(file.readAsStringSync());
    file.deleteSync();
    if (pid == null) return;
    try {
      // The number may belong to another program by now.
      final command = File('/proc/$pid/cmdline').readAsStringSync();
      if (!command.startsWith('${_folder(project).path}/mqtts-broker')) return;
    } on FileSystemException {
      return;
    }
    Process.killPid(pid);
    for (var i = 0; i < 50 && Directory('/proc/$pid/fd').existsSync(); i++) {
      await Future<void>.delayed(const Duration(milliseconds: 100));
    }
  }

  @override
  Future<Result<bool>> start(
    String projectDirectory, {
    required void Function(String output) onExit,
  }) async {
    if (_starting) return const Result(false, true, 'It is already starting.');
    _starting = true;
    try {
      await stop();
      final settings = load(projectDirectory);
      if (settings.error) return Result(false, true, settings.errorMessage);
      if (settings.data!.problem case final problem?) {
        return Result(false, true, problem);
      }
      await _stopLeftover(projectDirectory);
      final process = await Process.start(
        await _build(projectDirectory),
        settings.data!.flags(settings.data!.listen),
        workingDirectory: _folder(projectDirectory).path,
      );
      final output = <String>[];
      void collect(String line) {
        output.add(line);
        if (output.length > 40) output.removeAt(0);
      }

      final drained = Future.wait([
        for (final stream in [process.stdout, process.stderr])
          stream
              .transform(utf8.decoder)
              .transform(const LineSplitter())
              .forEach(collect),
      ]);
      // shortcut: a broker still up after a second counts as started.
      final early = await process.exitCode
          .then<int?>((code) => code)
          .timeout(const Duration(seconds: 1), onTimeout: () => null);
      if (early != null) {
        await drained;
        return Result(false, true, output.join('\n'));
      }
      _process = process;
      _running = projectDirectory;
      _file(projectDirectory, 'broker.pid').writeAsStringSync('${process.pid}');
      unawaited(
        process.exitCode.then((_) async {
          if (!identical(_process, process)) return; // stopped on purpose
          _process = null;
          _running = null;
          await drained;
          onExit(output.join('\n'));
        }),
      );
      return const Result(true, false, '');
    } catch (error) {
      return Result(false, true, 'Could not start the broker: $error');
    } finally {
      _starting = false;
    }
  }

  @override
  Future<void> stop() {
    if (_process == null) return _stopping; // still closing its ports
    return _stopping = _stop(_process!);
  }

  Future<void> _stop(Process process) async {
    final pid = _file(_running!, 'broker.pid');
    _process = null;
    _running = null;
    process.kill();
    await process.exitCode;
    if (pid.existsSync()) pid.deleteSync();
  }
}
