import 'package:omni_wire/core/enums/board.dart';
import 'package:flutter/foundation.dart';
import 'package:omni_wire/domain/entities/project.dart';
import 'package:omni_wire/domain/entities/result.dart';
import 'package:omni_wire/services/project/project_servcie.dart';
import 'package:state_shell/state_shell.dart';

class IdeShellViewmodel extends ChangeNotifier {
  IdeShellViewmodel(this.projectService);

  final ProjectServcie projectService;

  var tabsState = [false, false, false, false, false].toNotifier<List<bool>>();
  Project? currentProject;

  Future<Result<Project>> loadProject() async {
    final result = await projectService.loadProject();
    if (result.data != null) {
      currentProject = result.data;
      notifyListeners();
    }
    return result;
  }

  Future<Result<Project>> createProject(String name, Board board) async {
    final result = await projectService.createProject(name, board);
    if (result.data != null) {
      currentProject = result.data;
      notifyListeners();
    }
    return result;
  }

  Result<bool> saveProject() => projectService.saveProject(currentProject);

  void viewEmbeddedCodeBuilder() => tabsState.update((value) {
    List<bool> newList = List.from(value.map((ele) => ele = false).toList());
    newList[0] = true;
    return newList;
  });

  void viewAppBuilder() => tabsState.update((value) {
    List<bool> newList = List.from(value.map((ele) => ele = false).toList());
    newList[1] = true;
    return newList;
  });

  void viewConnection() => tabsState.update((_) => [false, false, true, false, false]);

  void viewFirmware() =>
      tabsState.update((_) => [false, false, false, true, false]);

  void viewBroker() =>
      tabsState.update((_) => [false, false, false, false, true]);
}
