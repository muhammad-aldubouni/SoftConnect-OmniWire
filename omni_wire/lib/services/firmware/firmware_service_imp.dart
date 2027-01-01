import 'dart:convert';
import 'dart:io';

import 'package:omni_wire/domain/entities/project.dart';
import 'package:omni_wire/domain/entities/result.dart';
import 'package:omni_wire/services/code_generator/code_generator_service.dart';
import 'package:omni_wire/services/firmware/firmware_service.dart';
import 'package:omni_wire/services/toolchain/toolchain.dart';

/// Builds with arduino-cli. The board's core must already be installed.
class FirmwareServiceImp implements FirmwareService {
  FirmwareServiceImp(this.generator, {String? executable})
    : _executable = executable ?? Platform.environment['OMNIWIRE_ARDUINO_CLI'];

  final CodeGeneratorService generator;
  final String? _executable;
  String get executable => _executable ?? Toolchain.instance.arduinoCli;

  @override
  Future<Result<List<String>>> ports() async {
    try {
      final json = await _json(['board', 'list', '--json']);
      // All serial ports: many ESP32 boards are not recognised by name.
      return Result(
        [
          for (final entry in json['detected_ports'] as List? ?? const [])
            if (entry['port']['protocol'] == 'serial')
              entry['port']['address'] as String,
        ],
        false,
        '',
      );
    } catch (error) {
      return Result(null, true, 'Could not list ports: $error');
    }
  }

  @override
  Future<Result<bool>> build(
    Project project,
    String projectDirectory, {
    String? port,
    String? connectionHeader,
    required void Function(String line) onLog,
  }) async {
    final sketch = generator.generate(project);
    if (sketch.error) return Result(false, true, sketch.errorMessage);

    try {
      // arduino-cli needs the file to have the same name as its folder.
      final folder = Directory('$projectDirectory/sketch')
        ..createSync(recursive: true);
      File('${folder.path}/sketch.ino').writeAsStringSync(sketch.data!);
      // Apart from the sketch, which the IDE shows: it holds the passwords.
      final header = File('${folder.path}/connection.h');
      if (connectionHeader != null) {
        header.writeAsStringSync(connectionHeader);
      } else if (header.existsSync()) {
        header.deleteSync();
      }

      await _installLibraries(project, generator.usesApp(project), onLog);
      await _run([
        'compile',
        '--fqbn',
        project.board.fqbn,
        if (port != null) ...['--upload', '--port', port],
        folder.path,
      ], onLog);
      return const Result(true, false, '');
    } catch (error) {
      return Result(false, true, '$error');
    }
  }

  Future<void> _installLibraries(
    Project project,
    bool online,
    void Function(String line) onLog,
  ) async {
    final needed = {
      if (online) 'PubSubClient': 'https://github.com/knolleary/pubsubclient',
      for (final component in project.components)
        for (final library in component.boards[project.board.name]!.libraries)
          library.name: library.url,
    };
    if (needed.isEmpty) return;

    final list = await _json(['lib', 'list', '--json']);
    final installed = {
      for (final entry in list['installed_libraries'] as List? ?? const [])
        entry['library']['name'] as String,
    };
    for (final MapEntry(key: name, value: url) in needed.entries) {
      if (installed.contains(name)) continue;
      try {
        await _run(['lib', 'install', name], onLog);
      } catch (_) {
        // Not in Arduino's index, so fetch it from its repository.
        if (url == null || !url.startsWith('https://')) rethrow;
        await _run(
          ['lib', 'install', '--git-url', url],
          onLog,
          environment: {'ARDUINO_LIBRARY_ENABLE_UNSAFE_INSTALL': 'true'},
        );
      }
    }
  }

  Future<Map<String, dynamic>> _json(List<String> arguments) async {
    final result = await Process.run(
      Toolchain.instance.require(executable),
      arguments,
      environment: Toolchain.instance.environment,
    );
    if (result.exitCode != 0) throw Exception(result.stderr);
    return jsonDecode(result.stdout as String) as Map<String, dynamic>;
  }

  Future<void> _run(
    List<String> arguments,
    void Function(String line) onLog, {
    Map<String, String>? environment,
  }) async {
    onLog('\$ arduino-cli ${arguments.join(' ')}');
    final process = await Process.start(
      Toolchain.instance.require(executable),
      arguments,
      environment: {...Toolchain.instance.environment, ...?environment},
    );
    Future<void> log(Stream<List<int>> stream) => stream
        .transform(const Utf8Decoder(allowMalformed: true))
        .transform(const LineSplitter())
        .forEach(onLog);
    await Future.wait([log(process.stdout), log(process.stderr)]);
    final code = await process.exitCode;
    if (code != 0) throw Exception('arduino-cli failed with code $code.');
  }
}
