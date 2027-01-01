import 'package:flutter/foundation.dart';
import 'package:omni_wire/domain/entities/app_controls.dart';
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

  /// The control whose settings are shown; the app's own when null.
  CodeBlock? selected;

  /// What went wrong last. Shown in the panel: the preview hides notices.
  String message = '';

  /// What an update of the controls did, or is about to do.
  String note = '';
  bool _replacing = false;

  bool get hasApp => _app != null;

  /// Copies the template's controls into the project's app. Asks for a second
  /// press when that would write over changes made in this project.
  void updateControls() {
    final app = _app;
    if (app == null) return;
    message = note = '';
    if (!_replacing) {
      final replaced = apps.controlsToReplace(app);
      if (replaced.error) {
        message = replaced.errorMessage;
        return notifyListeners();
      }
      if (replaced.data!.isNotEmpty) {
        _replacing = true;
        note =
            "This replaces this project's ${replaced.data!.join(', ')} with "
            "the template's. Press again to go ahead.";
        return notifyListeners();
      }
    }
    _replacing = false;
    final copied = apps.updateControls(app);
    if (copied.error) {
      message = copied.errorMessage;
    } else {
      note = copied.data!.isEmpty
          ? 'The controls are up to date.'
          : 'Copied from the template: ${copied.data!.join(', ')}.';
    }
    _typesApp = null; // read the list again
    notifyListeners();
  }

  Project? _project;
  String? _typesApp;
  List<CodeBlock> _types = [];
  CodeBlock? _appType;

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
      final all = result?.data ?? [];
      // Not a control: the settings of the app as a whole.
      _appType = all.where((type) => type.name == 'app').firstOrNull;
      _types = all.where((type) => type.name != 'app').toList();
      if (result != null && result.error) message = result.errorMessage;
    }
    _refresh();
    return _types;
  }

  /// The app's title, top card and layout, or null when this app has none.
  CodeBlock? get appearance {
    types; // loads them, and makes the settings
    return _appType == null ? null : shell.currentProject?.appearance;
  }

  /// Saved blocks carry their own settings; give them the ones their type has
  /// now, such as new icons, keeping the values.
  void _refresh() {
    final project = shell.currentProject;
    if (project == null) return;
    if (_appType != null) {
      project.appearance ??= CodeBlock(
        name: 'app',
        code: [],
        selections: _appType!.getCopy('').selections,
      );
    }
    for (final (block, type) in [
      if (project.appearance != null) (project.appearance!, _appType),
      for (final control in rooms.expand((room) => room.controls))
        (
          control,
          _types.where((t) => t.name == controlType(control)).firstOrNull,
        ),
    ]) {
      if (type == null || _upToDate(block, type)) continue;
      final values = {for (final s in block.selections) s.replace: s.value};
      final fresh = type.getCopy('').selections;
      for (final selection in fresh) {
        selection.value = values[selection.replace] ?? selection.value;
      }
      block.selections
        ..clear()
        ..addAll(fresh);
    }
  }

  bool _upToDate(CodeBlock block, CodeBlock type) =>
      block.selections.map((s) => '${s.replace}${s.items}').join() ==
      type.selections.map((s) => '${s.replace}${s.items}').join();

  void showApp() {
    selected = null;
    notifyListeners();
  }

  void moveControl(Room room, CodeBlock control, int by) {
    final from = room.controls.indexOf(control);
    final to = from + by;
    if (to < 0 || to >= room.controls.length) return;
    room.controls
      ..removeAt(from)
      ..insert(to, control);
    _changed();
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
    final used = workflowBlocks(shell.currentProject!)
        .any((block) => controlsUsedBy(block).contains(control.name));
    if (used) {
      message =
          '${controlLabel(control)} is used in a workflow. Remove it there '
          'first.';
      notifyListeners();
      return;
    }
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
    if (!['slider', 'stepper'].contains(controlType(control))) return null;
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
      message = note = '';
      _replacing = false;
    }
    notifyListeners();
  }

  void _changed() {
    final saved = shell.saveProject();
    final app = _app;
    final sent = app == null
        ? null
        : apps.writeScreen(app, rooms, shell.currentProject!.appearance);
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
