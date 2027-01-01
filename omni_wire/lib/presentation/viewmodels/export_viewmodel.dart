import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart';
import 'package:omni_wire/domain/entities/export_settings.dart';
import 'package:omni_wire/presentation/viewmodels/ide_shell_viewmodel.dart';
import 'package:omni_wire/presentation/viewmodels/notifications_viewmodel.dart';
import 'package:omni_wire/services/export/export_service.dart';
import 'package:omni_wire/services/export/server_files.dart';
import 'package:omni_wire/services/project/project_servcie.dart';

Future<String?> _pickFolder() async =>
    (await FilePicker.pickDirectory(dialogTitle: 'Where to save the zip'))
        ?.path;

class ExportViewmodel extends ChangeNotifier {
  ExportViewmodel(
    this.exporter,
    this.projects,
    this.shell,
    this.notices, {
    this.pickFolder = _pickFolder,
  }) {
    shell.addListener(notifyListeners);
  }

  final ExportService exporter;
  final ProjectServcie projects;
  final IdeShellViewmodel shell;
  final NotificationsViewmodel notices;
  final Future<String?> Function() pickFolder;

  bool busy = false;

  /// The last zip written.
  String? exported;

  /// How the last zip is installed.
  String installCommand = '';
  String? _exportedProject;

  String? get directory => projects.projectDirectory;

  /// [exported], while its project is open.
  String? get result => _exportedProject == directory ? exported : null;

  ExportSettings load() {
    final loaded = exporter.load(directory!);
    if (loaded.error) notices.error(loaded.errorMessage);
    return loaded.data ?? const ExportSettings();
  }

  Future<void> export(ExportSettings settings) async {
    final project = directory!;
    if (busy) return;
    if (settings.problem case final problem?) {
      notices.error(problem);
      return;
    }
    final saved = exporter.save(project, settings);
    if (saved.error) {
      notices.error(saved.errorMessage);
      return;
    }
    busy = true;
    notifyListeners();
    try {
      final folder = await pickFolder();
      if (folder == null) return;
      final made = await exporter.exportZip(project, settings, folder);
      if (made.error) {
        notices.error(made.errorMessage);
      } else {
        exported = made.data;
        installCommand = ServerFiles(settings).installCommand;
        _exportedProject = project;
        notices.success('Exported.');
      }
    } finally {
      busy = false;
      notifyListeners();
    }
  }

  @override
  void dispose() {
    shell.removeListener(notifyListeners);
    super.dispose();
  }
}
