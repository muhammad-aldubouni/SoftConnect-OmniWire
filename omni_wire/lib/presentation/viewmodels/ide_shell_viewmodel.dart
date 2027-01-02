import 'package:omni_wire/domain/entities/board.dart';
import 'package:flutter/foundation.dart';
import 'package:omni_wire/domain/entities/project.dart';
import 'package:omni_wire/domain/entities/result.dart';
import 'package:omni_wire/services/project/project_servcie.dart';
import 'package:state_shell/state_shell.dart';
import 'package:omni_wire/services/boards/boards_service_imp.dart';

enum LibrarySection {
  boards('Boards'),
  wifi('Wi-Fi'),
  components('Components'),
  controls('Controls'),
  updates('Project updates');

  const LibrarySection(this.label);

  final String label;
}

class IdeShellViewmodel extends ChangeNotifier {
  IdeShellViewmodel(this.projectService);

  final ProjectServcie projectService;

  /// Code, app, connection, firmware, broker, appearance, about,
  /// deploy, tools, library, export app.
  static const _tabs = 11;
  var tabsState = List.filled(_tabs, false).toNotifier<List<bool>>();
  Project? currentProject;

  /// The Library's open section.
  LibrarySection librarySection = LibrarySection.boards;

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

  /// Every board a project can be made for.
  List<Board> get boards => BoardsServiceImp.instance.all;

  /// Gives the open project its board as the file now describes it.
  void boardChanged(Board board) {
    if (currentProject?.board != board) return;
    currentProject!.board = board;
    notifyListeners();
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

  void viewTools() => _view(8);

  void viewLibrary() => _view(9);

  void viewAppExport() => _view(10);

  void _view(int tab) =>
      tabsState.update((_) => [for (var i = 0; i < _tabs; i++) i == tab]);
}
