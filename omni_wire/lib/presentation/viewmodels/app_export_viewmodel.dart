import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart';
import 'package:omni_wire/domain/entities/app_export_settings.dart';
import 'package:omni_wire/presentation/viewmodels/ide_shell_viewmodel.dart';
import 'package:omni_wire/presentation/viewmodels/notifications_viewmodel.dart';
import 'package:omni_wire/services/app_export/app_export_service.dart';
import 'package:omni_wire/services/project/project_servcie.dart';

Future<String?> _pickFolder() async =>
    (await FilePicker.pickDirectory(dialogTitle: 'Where to save the app'))
        ?.path;

class AppExportViewmodel extends ChangeNotifier {
  AppExportViewmodel(
    this.exporter,
    this.projects,
    this.shell,
    this.notices, {
    this.pickFolder = _pickFolder,
  }) {
    shell.addListener(notifyListeners);
  }

  final AppExportService exporter;
  final ProjectServcie projects;
  final IdeShellViewmodel shell;
  final NotificationsViewmodel notices;
  final Future<String?> Function() pickFolder;

  /// What is being built now.
  AppTarget? building;
  bool get busy => building != null;

  final log = <String>[];
  String? _exported;
  String? _of;

  String? get directory => projects.projectDirectory;

  /// The last file written, while its project is open.
  String? get result => _of == directory ? _exported : null;

  String? unavailable(AppTarget target) => exporter.unavailable(target);

  AppExportSettings load() {
    final loaded = exporter.load(directory!);
    if (loaded.error) notices.error(loaded.errorMessage);
    return loaded.data ?? const AppExportSettings();
  }

  Future<void> export(AppExportSettings settings, AppTarget target) async {
    final project = directory;
    final open = shell.currentProject;
    if (busy || project == null || open == null) return;
    if (settings.problem case final problem?) {
      notices.error(problem);
      return;
    }
    final saved = exporter.save(project, settings);
    if (saved.error) {
      notices.error(saved.errorMessage);
      return;
    }
    building = target;
    log.clear();
    _exported = null;
    notifyListeners();
    try {
      final folder = await pickFolder();
      if (folder == null) return;
      final made = await exporter.export(
        project,
        open.sections,
        open.appearance,
        settings,
        target,
        folder,
        onLog: (line) {
          log.add(line);
          if (log.length > 12) log.removeAt(0);
          notifyListeners();
        },
      );
      if (made.error) {
        notices.error(made.errorMessage);
      } else {
        _exported = made.data;
        _of = project;
        notices.success('${target.label} app exported.');
      }
    } finally {
      building = null;
      notifyListeners();
    }
  }

  @override
  void dispose() {
    shell.removeListener(notifyListeners);
    super.dispose();
  }
}
