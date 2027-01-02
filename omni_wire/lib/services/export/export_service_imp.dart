import 'dart:convert';
import 'dart:io';

import 'package:archive/archive.dart';
import 'package:omni_wire/domain/entities/export_settings.dart';
import 'package:omni_wire/domain/entities/result.dart';
import 'package:omni_wire/domain/models/export_settings_model.dart';
import 'package:omni_wire/services/export/export_service.dart';
import 'package:omni_wire/services/export/server_files.dart';
import 'package:omni_wire/services/toolchain/toolchain.dart';

class ExportServiceImp implements ExportService {
  ExportServiceImp({String? source, String? go})
    : source =
          source ??
          Platform.environment['OMNIWIRE_BROKER_SOURCE'] ??
          '../borker',
      _go = go ?? Platform.environment['OMNIWIRE_GO_EXECUTABLE'];

  /// The broker's Go code.
  final String source;
  final String? _go;
  String get go => _go ?? Toolchain.instance.go;

  /// Apart from the local broker's settings: this one describes a server.
  File _settings(String project) => File('$project/export.json');

  @override
  Result<ExportSettings> load(String projectDirectory) {
    try {
      final file = _settings(projectDirectory);
      return Result(
        file.existsSync()
            ? ExportSettingsModel.fromJson(
                jsonDecode(file.readAsStringSync()) as Map<String, dynamic>,
              )
            : const ExportSettings(),
        false,
        '',
      );
    } catch (error) {
      return Result(null, true, 'Could not read the export settings: $error');
    }
  }

  @override
  Result<bool> save(String projectDirectory, ExportSettings settings) {
    try {
      _settings(projectDirectory)
          .writeAsStringSync(jsonEncode(ExportSettingsModel.toJson(settings)));
      return const Result(true, false, '');
    } catch (error) {
      return Result(false, true, 'Could not save the export settings: $error');
    }
  }

  @override
  Future<Result<Map<String, List<int>>>> bundle(
    String projectDirectory,
    ExportSettings settings,
  ) async {
    if (settings.problem case final problem?) {
      return Result(null, true, problem);
    }
    final users = File('$projectDirectory/broker/users.json');
    Directory? work;
    try {
      if (!users.existsSync() ||
          (jsonDecode(users.readAsStringSync()) as Map).isEmpty) {
        return const Result(
          null,
          true,
          'Add a login on the Broker page first: without one nothing can '
          'connect.',
        );
      }
      // Only this user may read it: it holds private keys.
      work = Directory.systemTemp.createTempSync('omni-export-');
      final binary = '${work.path}/mqtts-broker';
      final built = await Process.run(
        Toolchain.instance.require(go),
        ['build', '-trimpath', '-ldflags=-s -w', '-o', binary, '.'],
        workingDirectory: Directory(source).absolute.path,
        // Without cgo it needs nothing from the server's system.
        environment: {
          ...Toolchain.instance.environment,
          'CGO_ENABLED': '0',
          'GOOS': settings.os.goOs,
          'GOARCH': settings.cpu.goArch,
          'GOARM': '6',
        },
      );
      if (built.exitCode != 0) {
        return Result(null, true, 'go build failed: ${built.stderr}');
      }

      final files = ServerFiles(settings);
      final bundle = <String, List<int>>{
        files.program: File(binary).readAsBytesSync(),
        'users.json': users.readAsBytesSync(),
        for (final MapEntry(:key, :value) in files.files.entries)
          key: utf8.encode(value),
      };

      if (settings.certificates == CertificateSource.omniwire) {
        final failed = await _certificates(projectDirectory, settings, work);
        if (failed != null) return Result(null, true, failed);
        for (final name in ['ca.crt', 'server.crt', 'server.key']) {
          bundle['certs/$name'] = File('${work.path}/certs/$name')
              .readAsBytesSync();
        }
      }
      return Result(bundle, false, '');
    } catch (error) {
      return Result(null, true, 'Could not pack the broker: $error');
    } finally {
      work?.deleteSync(recursive: true);
    }
  }

  @override
  Future<Result<String>> exportZip(
    String projectDirectory,
    ExportSettings settings,
    String folder,
  ) async {
    final packed = await bundle(projectDirectory, settings);
    if (packed.error) return Result(null, true, packed.errorMessage);
    try {
      // The zip carries no Unix permissions: the scripts set them.
      final archive = Archive();
      for (final MapEntry(:key, :value) in packed.data!.entries) {
        archive.addFile(
          ArchiveFile('${ServerFiles.service}/$key', value.length, value),
        );
      }
      final project = Directory(projectDirectory).uri.pathSegments
          .where((part) => part.isNotEmpty)
          .last;
      final zip = File(
        '$folder/${ServerFiles.service}-$project-'
        '${settings.os.name}-${settings.cpu.goArch}.zip',
      );
      zip.createSync();
      if (!Platform.isWindows) await Process.run('chmod', ['600', zip.path]);
      zip.writeAsBytesSync(ZipEncoder().encode(archive));
      return Result(zip.path, false, '');
    } catch (error) {
      return Result(null, true, 'Could not export the broker: $error');
    }
  }

  /// Makes the server's certificate in [work], so the local broker keeps its
  /// own. Returns what went wrong, or null.
  Future<String?> _certificates(
    String project,
    ExportSettings settings,
    Directory work,
  ) async {
    const authority = ['ca.crt', 'ca.key'];
    final kept = Directory('$project/broker/certs');
    final made = Directory('${work.path}/certs')..createSync();
    for (final name in authority) {
      final file = File('${kept.path}/$name');
      if (file.existsSync()) file.copySync('${made.path}/$name');
    }
    final run = await Process.run(
      Toolchain.instance.require(go),
      [
        'run',
        './gencerts',
        settings.host,
        settings.certificateDays,
        made.absolute.path,
      ],
      workingDirectory: Directory(source).absolute.path,
      environment: Toolchain.instance.environment,
    );
    if (run.exitCode != 0) {
      return 'Could not make the certificate: ${run.stderr}';
    }
    // A project's first authority is its own from now on: boards trust it.
    if (!File('${kept.path}/ca.key').existsSync()) {
      kept.createSync(recursive: true);
      for (final name in authority) {
        File('${made.path}/$name').copySync('${kept.path}/$name');
      }
      if (!Platform.isWindows) {
        await Process.run('chmod', ['600', '${kept.path}/ca.key']);
      }
    }
    return null;
  }
}
