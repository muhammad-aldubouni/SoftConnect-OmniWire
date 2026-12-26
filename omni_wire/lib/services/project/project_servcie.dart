import 'package:omni_wire/domain/entities/project.dart';
import 'package:omni_wire/domain/entities/result.dart';

abstract interface class ProjectServcie {
  Result<bool> saveProject(Project? project);
  Future<Result<Project>> loadProject();
  Future<Result<Project>> createProject(String name);
}
