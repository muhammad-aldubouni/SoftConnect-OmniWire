import 'package:omni_wire/domain/entities/project.dart';
import 'package:omni_wire/domain/entities/result.dart';

abstract interface class ProjectServcie {
  Result<bool> saveProject(Map<String, dynamic> rowProject, String path);
  Result<Project> loadProject(String projectPath);
  //bool createNewProject(String path);
}
