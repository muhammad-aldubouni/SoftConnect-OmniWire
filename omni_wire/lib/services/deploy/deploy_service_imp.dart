import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:dartssh2/dartssh2.dart';
import 'package:omni_wire/domain/entities/deploy_target.dart';
import 'package:omni_wire/domain/entities/export_settings.dart';
import 'package:omni_wire/domain/entities/result.dart';
import 'package:omni_wire/domain/models/deploy_target_model.dart';
import 'package:omni_wire/services/deploy/deploy_service.dart';
import 'package:omni_wire/services/deploy/remote_shell.dart';
import 'package:omni_wire/services/deploy/ssh_shell.dart';
import 'package:omni_wire/services/export/export_service.dart';
import 'package:omni_wire/services/export/server_files.dart';

class DeployServiceImp implements DeployService {
  DeployServiceImp(this.exporter, {this.connect = SshShell.connect});

  final ExportService exporter;
  final RemoteConnect connect;

  static const _stateMarker = 'omniwire-state:';

  File _target(String project) => File('$project/deploy.json');

  @override
  Result<DeployTarget> load(String projectDirectory) {
    try {
      final file = _target(projectDirectory);
      return Result(
        file.existsSync()
            ? DeployTargetModel.fromJson(
                jsonDecode(file.readAsStringSync()) as Map<String, dynamic>,
              )
            : const DeployTarget(),
        false,
        '',
      );
    } catch (error) {
      return Result(null, true, 'Could not read the server settings: $error');
    }
  }

  @override
  Result<bool> save(String projectDirectory, DeployTarget target) {
    try {
      _target(projectDirectory)
          .writeAsStringSync(jsonEncode(DeployTargetModel.toJson(target)));
      return const Result(true, false, '');
    } catch (error) {
      return Result(false, true, 'Could not save the server settings: $error');
    }
  }

  @override
  Future<Result<ServerStatus>> perform(
    String projectDirectory,
    DeployTarget target,
    SshSecrets secrets,
    DeployAction action,
  ) async {
    if (target.problem case final problem?) return Result(null, true, problem);
    RemoteShell? shell;
    try {
      shell = await connect(target, secrets);
      final (os, cpu) = await _detect(shell);
      final run = os == ServerOs.windows
          ? _powershell(shell)
          : await _root(shell, secrets.password);
      final server = _settings(target, os, cpu);
      final files = ServerFiles(server);

      if (action == DeployAction.deploy) {
        await _deploy(shell, run, projectDirectory, server);
      } else if (action != DeployAction.check) {
        _done(await run(files.controlScript(action)));
      }

      final status = _done(await run(files.statusScript));
      // A login script may print before it, so the marker is searched for.
      final lines = const LineSplitter().convert(status);
      final at = lines.indexWhere((line) => line.startsWith(_stateMarker));
      final state = at < 0
          ? null
          : BrokerState.values.asNameMap()[lines[at]
                .substring(_stateMarker.length)
                .trim()];
      if (state == null) {
        throw _Failed('The server gave no status: ${status.trim()}');
      }
      return Result(
        ServerStatus(
          state: state,
          system: '${os.label}, ${cpu.goArch}',
          log: lines.skip(at + 1).join('\n').trimRight(),
        ),
        false,
        '',
      );
    } on UnknownServer catch (unknown) {
      if (target.fingerprint.isNotEmpty) {
        return const Result(
          null,
          true,
          "The server's identity changed. If you did not reinstall it, someone "
          'may be in between. Otherwise press Forget and connect again.',
        );
      }
      return Result(
        ServerStatus(unknownFingerprint: unknown.fingerprint),
        false,
        '',
      );
    } on _Failed catch (failed) {
      return Result(null, true, failed.message);
    } on SSHAuthError {
      return const Result(
        null,
        true,
        'The server refused the login: check the user name, password or key.',
      );
    } on SSHKeyDecryptError {
      return const Result(null, true, "Check the key's passphrase.");
    } catch (error) {
      return Result(null, true, 'Could not reach the server: $error');
    } finally {
      shell?.close();
    }
  }

  ExportSettings _settings(DeployTarget target, ServerOs os, ServerCpu cpu) {
    final chosen = target.server;
    return ExportSettings(
      os: os,
      cpu: cpu,
      certificates: chosen.certificates,
      host: chosen.host.isEmpty ? target.host : chosen.host,
      listen: chosen.listen,
      mqttsPort: chosen.mqttsPort,
      wssPort: chosen.wssPort,
      tcpPort: chosen.tcpPort,
      wsPort: chosen.wsPort,
      certificateDays: chosen.certificateDays,
      certificatePath: chosen.certificatePath,
      keyPath: chosen.keyPath,
    );
  }

  Future<void> _deploy(
    RemoteShell shell,
    Future<RemoteOutput> Function(String) run,
    String project,
    ExportSettings server,
  ) async {
    final bundle = await exporter.bundle(project, server);
    if (bundle.error) throw _Failed(bundle.errorMessage);
    final folder =
        'omniwire-upload-${Random.secure().nextInt(1 << 32).toRadixString(16)}';
    final leftover =
        'The folder $folder may still be in your home folder on the server. It '
        'holds the private key: delete it.';
    // It holds the logins and the private key.
    Future<bool> remove() async {
      try {
        final done = server.os == ServerOs.windows
            ? await run("Remove-Item -Recurse -Force '$folder'")
            : await shell.run("rm -rf '$folder'");
        return done.code == 0;
      } catch (_) {
        return false;
      }
    }

    try {
      await shell.upload(folder, bundle.data!);
      _done(await run(ServerFiles(server).installScript(folder)));
    } catch (error) {
      // The first failure is the one to report, whatever the cleanup does.
      if (await remove()) rethrow;
      final reason = error is _Failed ? error.message : '$error';
      throw _Failed('$reason\n$leftover');
    }
    if (!await remove()) throw _Failed(leftover);
  }

  /// The last line printed: a login script may print before the answer.
  static String _answer(RemoteOutput result) =>
      result.output.trim().split('\n').last.trim();

  Future<(ServerOs, ServerCpu)> _detect(RemoteShell shell) async {
    final unix = await shell.run(
      'echo "omniwire-system:\$(uname -s):\$(uname -m)"',
    );
    // cmd prints the line as it is, PowerShell with both answers empty.
    final found = RegExp(
      r'^omniwire-system:([^:$\s]+):([^:$\s]+)\s*$',
      multiLine: true,
    ).firstMatch(unix.output);
    final name = found?.group(1) ?? '';
    var os = switch (name) {
      'Linux' => ServerOs.linux,
      'Darwin' => ServerOs.mac,
      _ => null,
    };
    var machine = found?.group(2) ?? '';
    // Windows has no uname, or one from Git.
    if (name.isEmpty || RegExp('^(MINGW|MSYS|CYGWIN)').hasMatch(name)) {
      final windows = await _powershell(shell)(r'$env:PROCESSOR_ARCHITECTURE');
      if (windows.code == 0) {
        os = ServerOs.windows;
        machine = _answer(windows);
      }
    }
    final cpu = switch (machine.toLowerCase()) {
      'x86_64' || 'amd64' => ServerCpu.x64,
      'aarch64' || 'arm64' => ServerCpu.arm64,
      'armv6l' || 'armv7l' || 'armv8l' => ServerCpu.arm,
      _ => null,
    };
    if (os == null || cpu == null || !os.cpus.contains(cpu)) {
      throw _Failed('This server is not supported: $name $machine');
    }
    return (os, cpu);
  }

  /// Encoded, so it does not matter whether SSH starts cmd or PowerShell.
  Future<RemoteOutput> Function(String) _powershell(RemoteShell shell) =>
      (script) {
        final wrapped =
            "\$ProgressPreference = 'SilentlyContinue'\n"
            'try {\n$script\n} catch { "\$(\$_.Exception.Message)"; exit 1 }';
        final encoded = base64Encode([
          for (final unit in wrapped.codeUnits) ...[unit & 0xFF, unit >> 8],
        ]);
        return shell.run(
          'powershell -NoProfile -NonInteractive -ExecutionPolicy Bypass '
          '-EncodedCommand $encoded',
        );
      };

  /// Runs shell scripts as root. The password only ever goes to sudo's input.
  Future<Future<RemoteOutput> Function(String)> _root(
    RemoteShell shell,
    String password,
  ) async {
    String quoted(String script) => "'${script.replaceAll("'", r"'\''")}'";
    if (_answer(await shell.run('id -u')) == '0') {
      return (script) => shell.run('sh -c ${quoted(script)}');
    }
    if ((await shell.run('sudo -n true')).code == 0) {
      return (script) => shell.run('sudo -n sh -c ${quoted(script)}');
    }
    if (password.isEmpty) {
      throw const _Failed(
        'Enter the password: sudo on the server asks for it.',
      );
    }
    final input = '$password\n';
    if ((await shell.run("sudo -S -p '' true", input: input)).code != 0) {
      throw const _Failed(
        'sudo refused: check the password, and that this user may use sudo.',
      );
    }
    return (script) =>
        shell.run("sudo -S -p '' sh -c ${quoted(script)}", input: input);
  }

  String _done(RemoteOutput result) {
    if (result.code != 0) {
      final said = '${result.output}\n${result.errors}'.trim();
      throw _Failed('The server reported: $said');
    }
    return result.output;
  }
}

class _Failed implements Exception {
  const _Failed(this.message);

  final String message;
}
