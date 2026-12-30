import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:omni_wire/core/enums/board.dart';
import 'package:omni_wire/services/project/project_service_imp.dart';

void main() {
  late Directory temporaryDirectory;
  late _FakeProjectPathPicker pathPicker;
  late ProjectServiceLinux projectService;

  setUp(() {
    temporaryDirectory = Directory.systemTemp.createTempSync(
      'omni-wire-project-',
    );
    pathPicker = _FakeProjectPathPicker(
      projectDirectory: temporaryDirectory.path,
    );
    projectService = ProjectServiceLinux(pathPicker: pathPicker);
  });

  tearDown(() {
    temporaryDirectory.deleteSync(recursive: true);
  });

  test('creates a project that can be loaded and saved', () async {
    final createResult = await projectService.createProject(
      'example',
      Board.arduinoUno,
    );
    final statePath = File(
      '${temporaryDirectory.path}${Platform.pathSeparator}'
      'example${Platform.pathSeparator}state',
    );

    expect(createResult.error, isFalse);
    expect(createResult.data?.name, 'example');
    expect(statePath.existsSync(), isTrue);

    final saveResult = projectService.saveProject(createResult.data);
    expect(saveResult.error, isFalse);
    expect(saveResult.data, isTrue);
    expect(statePath.readAsStringSync(), contains('"name":"example"'));

    final loadResult = await ProjectServiceLinux(
      pathPicker: _FakeProjectPathPicker(projectFile: statePath.path),
    ).loadProject();
    expect(loadResult.error, isFalse);
    expect(loadResult.data?.name, 'example');
    expect(loadResult.data?.board, Board.arduinoUno);
    expect(
      loadResult.data?.path,
      Directory('${temporaryDirectory.path}${Platform.pathSeparator}example')
          .path,
    );
  });

  test('does not replace an existing project', () async {
    final firstResult = await projectService.createProject(
      'example',
      Board.arduinoUno,
    );
    final statePath = File(
      '${temporaryDirectory.path}${Platform.pathSeparator}'
      'example${Platform.pathSeparator}state',
    );
    statePath.writeAsStringSync('keep existing data');

    final secondResult = await projectService.createProject(
      'example',
      Board.arduinoUno,
    );

    expect(firstResult.error, isFalse);
    expect(secondResult.error, isTrue);
    expect(statePath.readAsStringSync(), 'keep existing data');
  });

  test('rejects project names that are not directory names', () async {
    final result = await projectService.createProject(
      '../outside',
      Board.arduinoUno,
    );

    expect(result.error, isTrue);
    expect(result.data, isNull);
  });
}

class _FakeProjectPathPicker implements ProjectPathPicker {
  _FakeProjectPathPicker({this.projectDirectory, this.projectFile});

  final String? projectDirectory;
  final String? projectFile;

  @override
  Future<String?> pickProjectDirectory() async => projectDirectory;

  @override
  Future<String?> pickProjectFile() async => projectFile;
}
