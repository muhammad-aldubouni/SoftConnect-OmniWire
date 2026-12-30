import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:omni_wire/services/app_previewer/app_preview_project_config.dart';
import 'package:omni_wire/services/app_project/app_project_service_imp.dart';
import 'package:omni_wire/services/connection/connection_service_imp.dart';
import 'package:omni_wire/core/enums/board.dart';
import 'package:omni_wire/domain/entities/project.dart';
import 'package:omni_wire/domain/entities/result.dart';
import 'package:omni_wire/presentation/viewmodels/firmware_viewmodel.dart';
import 'package:omni_wire/presentation/viewmodels/ide_shell_viewmodel.dart';
import 'package:omni_wire/presentation/viewmodels/notifications_viewmodel.dart';
import 'package:omni_wire/services/code_generator/code_generator_service_imp.dart';
import 'package:omni_wire/services/firmware/firmware_service.dart';
import 'package:omni_wire/services/project/project_service_imp.dart';

class _Picker implements ProjectPathPicker {
  _Picker(this.directory);
  final String directory;

  @override
  Future<String?> pickProjectDirectory() async => directory;

  @override
  Future<String?> pickProjectFile() async => null;
}

/// Replays build output and records what the viewmodel showed after each line.
class _Firmware implements FirmwareService {
  late FirmwareViewmodel vm;
  final seen = <(String, double?)>[];

  @override
  Future<Result<List<String>>> ports() async =>
      const Result(['/dev/ttyUSB0'], false, '');

  @override
  Future<Result<bool>> build(
    Project project,
    String projectDirectory, {
    String? port,
    String? connectionHeader,
    required void Function(String line) onLog,
  }) async {
    for (final line in [
      r'$ arduino-cli lib install ESP32Servo',
      r'$ arduino-cli compile --fqbn esp32:esp32:esp32 sketch',
      'Sketch uses 273435 bytes (20%) of program storage space.',
      'Global variables use 23324 bytes (7%) of dynamic memory.',
      'Writing at 0x00010000 [=====>    ]  45.5% 100/200 bytes',
    ]) {
      onLog(line);
      seen.add((vm.stage, vm.progress));
    }
    return const Result(true, false, '');
  }
}

void main() {
  test('build output drives the stage, progress and memory use', () async {
    final temporary = Directory.systemTemp.createTempSync('omni-progress-');
    addTearDown(() => temporary.deleteSync(recursive: true));
    final projects = ProjectServiceLinux(pathPicker: _Picker(temporary.path));
    final shell = IdeShellViewmodel(projects);
    await shell.createProject('p', Board.esp32);
    final service = _Firmware();
    final notices = NotificationsViewmodel();
    addTearDown(notices.dispose);
    final vm = FirmwareViewmodel(
      shell,
      CodeGeneratorServiceImp(),
      service,
      projects,
      notices,
      ConnectionServiceImp(),
      AppProjectServiceImp(AppPreviewProjectConfig()),
    );
    service.vm = vm;
    await vm.refreshPorts();

    await vm.build(upload: true);

    expect(service.seen, [
      ('Installing libraries', null),
      ('Compiling', null),
      // A memory percentage must not look like progress.
      ('Uploading', null),
      ('Uploading', null),
      ('Uploading', 0.455),
    ]);
    expect((vm.flashUsed, vm.ramUsed, vm.busy), (0.2, 0.07, false));
    expect(notices.notices.single.message, 'Uploaded.');
  });
}
