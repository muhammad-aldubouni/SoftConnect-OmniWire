import 'dart:convert';
import 'dart:io';

import 'package:omni_wire/domain/entities/project.dart';
import 'package:omni_wire/domain/entities/result.dart';
import 'package:omni_wire/domain/models/project_model.dart';
import 'package:omni_wire/services/project/project_servcie.dart';

class ProjectServiceImp implements ProjectServcie {
  @override
  Result<bool> saveProject(Map<String, dynamic> project, String path) {
    try {
      File file = File(path);
      String projectData = jsonEncode(project);
      file.writeAsStringSync(projectData);
      return Result(true, false, "");
    } catch (e) {
      return Result(false, true, e.toString());
    }
  }

  @override
  Result<Project> loadProject(String path) {
    try {
      File file = File(path);
      var decodedProject = jsonDecode(file.readAsStringSync());
      return Result(
        ProjectModel.fromJson(decodedProject).toEntity(),
        false,
        "",
      );
    } catch (e) {
      return Result(null, false, e.toString());
    }
  }
}
