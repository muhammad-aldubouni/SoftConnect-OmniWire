import 'package:omni_wire/domain/entities/board.dart';

import 'dart:convert';
import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:omni_wire/domain/entities/project.dart';
import 'package:omni_wire/domain/entities/result.dart';
import 'package:omni_wire/domain/models/project_model.dart';
import 'package:omni_wire/services/project/project_servcie.dart';

class ProjectServiceLinux implements ProjectServcie {
  ProjectServiceLinux({ProjectPathPicker? pathPicker})
    : _pathPicker = pathPicker ?? FilePickerProjectPathPicker();

  final ProjectPathPicker _pathPicker;
  String? _activeProjectStatePath;

  @override
  String? get projectDirectory => _activeProjectStatePath == null
      ? null
      : File(_activeProjectStatePath!).parent.path;

  @override
  Future<Result<Project>> loadProject() async {
    try {
      final path = await _pathPicker.pickProjectFile();
      if (path == null) return const Result(null, false, '');
      if (path.isEmpty) {
        return const Result(
          null,
          true,
          'The selected file path is not available on this platform.',
        );
      }

      final contents = File(path).readAsStringSync();
      final decodedProject = jsonDecode(contents) as Map<String, dynamic>;
      final project = ProjectModel.fromJson(decodedProject).toEntity();
      _activeProjectStatePath = path;
      return Result(project, false, '');
    } catch (error) {
      return Result(null, true, 'Could not open project: $error');
    }
  }

  @override
  Future<Result<Project>> createProject(String name, Board board) async {
    try {
      final parentDirectory = await _pathPicker.pickProjectDirectory();
      if (parentDirectory == null) return const Result(null, false, '');
      if (name.trim().isEmpty ||
          name == '.' ||
          name == '..' ||
          name.contains('/') ||
          name.contains('\\')) {
        return const Result(
          null,
          true,
          'Project name must be a directory name.',
        );
      }

      final rootDirectory = Directory(parentDirectory).absolute;
      final projectDirectory = Directory(
        '${rootDirectory.path}${Platform.pathSeparator}$name',
      );
      if (projectDirectory.existsSync()) {
        return const Result(
          null,
          true,
          'A project with that name already exists.',
        );
      }

      projectDirectory.createSync(recursive: true);
      final project = Project(
        name: name,
        path: projectDirectory.path,
        board: board,
        components: [],
        workflows: [],
        controls: [],
        sections: [],
      );
      final statePath =
          '${projectDirectory.path}${Platform.pathSeparator}state';
      final projectJson = ProjectModel.fromEntity(project).toJson();
      File(statePath).writeAsStringSync(jsonEncode(projectJson));
      _activeProjectStatePath = statePath;
      return Result(project, false, '');
    } catch (error) {
      return Result(null, true, 'Could not create project: $error');
    }
  }

  @override
  Result<bool> saveProject(Project? project) {
    if (project == null || _activeProjectStatePath == null) {
      return const Result(false, true, 'There is no project to save.');
    }

    try {
      final projectJson = ProjectModel.fromEntity(project).toJson();
      File(_activeProjectStatePath!).writeAsStringSync(jsonEncode(projectJson));
      return const Result(true, false, '');
    } catch (error) {
      return Result(false, true, 'Could not save project: $error');
    }
  }
}

abstract interface class ProjectPathPicker {
  Future<String?> pickProjectFile();
  Future<String?> pickProjectDirectory();
}

class FilePickerProjectPathPicker implements ProjectPathPicker {
  @override
  Future<String?> pickProjectFile() async {
    final selection = await FilePicker.pickFile(
      dialogTitle: 'Open project state file',
    );
    return selection?.path;
  }

  @override
  Future<String?> pickProjectDirectory() async {
    return (await FilePicker.pickDirectory(
      dialogTitle: 'Choose a location for the project',
    ))?.path;
  }
}
