import 'package:omni_wire/domain/entities/board.dart';
import 'package:omni_wire/domain/entities/project.dart';
import 'package:omni_wire/domain/entities/result.dart';

abstract interface class ProjectServcie {
  /// The folder of the open project, or null when none is open.
  String? get projectDirectory;
  Result<bool> saveProject(Project? project);
  Future<Result<Project>> loadProject();
  Future<Result<Project>> createProject(String name, Board board);
}
