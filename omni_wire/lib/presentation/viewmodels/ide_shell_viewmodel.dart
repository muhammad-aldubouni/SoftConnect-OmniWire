import 'package:omni_wire/core/enums/board.dart';
import 'package:flutter/foundation.dart';
import 'package:omni_wire/domain/entities/project.dart';
import 'package:omni_wire/domain/entities/result.dart';
import 'package:omni_wire/services/project/project_servcie.dart';
import 'package:state_shell/state_shell.dart';

class IdeShellViewmodel extends ChangeNotifier {
  IdeShellViewmodel(this.projectService);

  final ProjectServcie projectService;

  /// Code, app, connection, firmware, broker, appearance, about,
  /// deploy.
  static const _tabs = 8;
  var tabsState = List.filled(_tabs, false).toNotifier<List<bool>>();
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

  void viewEmbeddedCodeBuilder() => _view(0);

  void viewAppBuilder() => _view(1);

  void viewConnection() => _view(2);

  void viewFirmware() => _view(3);

  void viewBroker() => _view(4);

  void viewAppearance() => _view(5);

  void viewAbout() => _view(6);

  void viewDeploy() => _view(7);

  void _view(int tab) =>
      tabsState.update((_) => [for (var i = 0; i < _tabs; i++) i == tab]);
}
