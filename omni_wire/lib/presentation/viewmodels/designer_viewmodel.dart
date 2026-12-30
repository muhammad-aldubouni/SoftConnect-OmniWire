import 'package:flutter/foundation.dart';
import 'package:omni_wire/domain/entities/code_block.dart';
import 'package:omni_wire/domain/entities/project.dart';
import 'package:omni_wire/domain/entities/room.dart';
import 'package:omni_wire/domain/entities/selection.dart';
import 'package:omni_wire/presentation/viewmodels/ide_shell_viewmodel.dart';
import 'package:omni_wire/services/app_project/app_project_service.dart';
import 'package:omni_wire/services/project/project_servcie.dart';

/// Designs the open project's app. Every change is saved and sent to the app.
class DesignerViewmodel extends ChangeNotifier {
  DesignerViewmodel(this.shell, this.projects, this.apps) {
    _project = shell.currentProject;
    shell.addListener(_projectChanged);
  }

  final IdeShellViewmodel shell;
  final ProjectServcie projects;
  final AppProjectService apps;

  /// The control whose settings are shown.
  CodeBlock? selected;

  /// What went wrong last. Shown in the panel: the preview hides notices.
  String message = '';

  Project? _project;
  String? _typesApp;
  List<CodeBlock> _types = [];

  List<Room> get rooms => shell.currentProject?.sections ?? const [];

  String? get _app {
    final directory = projects.projectDirectory;
    return directory == null ? null : apps.findApp(directory);
  }

  /// Empty until the project's app has been made.
  List<CodeBlock> get types {
    final app = _app;
    if (app != _typesApp) {
      _typesApp = app;
      final result = app == null ? null : apps.controlTypes(app);
      _types = result?.data ?? [];
      if (result != null && result.error) message = result.errorMessage;
    }
    return _types;
  }

  void addRoom() {
    shell.currentProject!.sections.add(Room('Room ${rooms.length + 1}'));
    _changed();
  }

  void renameRoom(Room room, String name) {
    room.name = name;
    _changed();
  }

  void removeRoom(Room room) {
    if (room.controls.isNotEmpty) {
      message = 'Remove the controls in ${room.name} first.';
      notifyListeners();
      return;
    }
    shell.currentProject!.sections.remove(room);
    _changed();
  }

  void addControl(Room room, CodeBlock type) {
    // One past the highest number in use, so two never share a topic.
    var highest = 0;
    for (final control in rooms.expand((room) => room.controls)) {
      final number = int.tryParse(control.name.split('_').last) ?? 0;
      if (number > highest) highest = number;
    }
    final copy = type.getCopy('');
    selected = CodeBlock(
      name: '${type.name}_${highest + 1}',
      code: copy.code,
      boardCode: copy.boardCode,
      selections: copy.selections,
    );
    room.controls.add(selected!);
    _changed();
  }

  void removeControl(Room room, CodeBlock control) {
    room.controls.remove(control);
    if (selected == control) selected = null;
    _changed();
  }

  void select(CodeBlock control) {
    selected = control;
    notifyListeners();
  }

  void setValue(Selection selection, String value) {
    selection.value = value;
    _changed();
  }

  /// Why the app cannot use a control's settings as typed, or null.
  String? warning(CodeBlock control) {
    if (controlType(control) != 'slider') return null;
    double? value(String name) => double.tryParse(
      control.selections.where((s) => s.replace == name).firstOrNull?.value ??
          '',
    );
    final (min, max, step) = (value('min'), value('max'), value('step'));
    if (min == null || max == null || step == null) {
      return 'Minimum, maximum and step must be numbers.';
    }
    if (max <= min) return 'Maximum must be above minimum.';
    return step > 0 ? null : 'Step must be above zero.';
  }

  void _projectChanged() {
    if (!identical(shell.currentProject, _project)) {
      _project = shell.currentProject;
      selected = null;
      message = '';
    }
    notifyListeners();
  }

  void _changed() {
    final saved = shell.saveProject();
    final app = _app;
    final sent = app == null ? null : apps.writeScreen(app, rooms);
    message = saved.error
        ? saved.errorMessage
        : sent != null && sent.error
        ? sent.errorMessage
        : '';
    notifyListeners();
  }

  @override
  void dispose() {
    shell.removeListener(_projectChanged);
    super.dispose();
  }
}
