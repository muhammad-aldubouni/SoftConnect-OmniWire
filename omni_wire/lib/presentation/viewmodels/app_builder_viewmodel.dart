import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:omni_wire/presentation/viewmodels/ide_shell_viewmodel.dart';
import 'package:omni_wire/services/app_previewer/app_preview_project_config.dart';
import 'package:omni_wire/services/app_previewer/app_preview_runner_service.dart';
import 'package:omni_wire/services/app_project/app_project_service.dart';
import 'package:omni_wire/services/project/project_servcie.dart';

class AppBuilderViewModel extends ChangeNotifier {
  AppBuilderViewModel({
    required this.runner,
    required this.projectConfig,
    required this.projectService,
    required this.appProjects,
    required this.shell,
    this.prepare,
  });

  final AppPreviewRunnerService runner;
  final AppPreviewProjectConfig projectConfig;
  final ProjectServcie projectService;
  final AppProjectService appProjects;
  final IdeShellViewmodel shell;

  /// Gets the project's broker ready once its app exists.
  final Future<void> Function(String folder)? prepare;

  String? previewUrl;
  Object? previewError;
  bool isStarting = false;
  StreamSubscription<AppPreviewRunnerEvent>? _runnerEvents;

  /// The project the preview belongs to.
  String? _shownProject;
  Future<void> _starting = Future.value();

  bool get hasProject => projectService.projectDirectory != null;

  /// Previews the open project's app. Calls run one after another, so switching
  /// projects during a start is safe.
  Future<void> start() => _starting = _starting.then((_) => _start());

  Future<void> _start() async {
    final project = projectService.projectDirectory;
    // Taken now: another project may be open after the awaits.
    final rooms = shell.currentProject?.sections ?? [];
    final appearance = shell.currentProject?.appearance;
    if (project == null || (project == _shownProject && previewUrl != null)) {
      return;
    }
    _runnerEvents ??= runner.events.listen(_handleRunnerEvent);
    _shownProject = project;
    previewUrl = null;
    previewError = null;
    isStarting = true;
    notifyListeners();

    try {
      await runner.stop();
      final app = await appProjects.ensureApp(project);
      if (app.error) throw StateError(app.errorMessage);
      // Before the screen is read by a new preview: the app's login.
      await prepare?.call(project);
      final screen = appProjects.writeScreen(app.data!, rooms, appearance);
      if (screen.error) throw StateError(screen.errorMessage);
      notifyListeners(); // the designer can now list the app's controls
      await runner.stopLeftover(app.data!);
      final built = _screenOf(app.data!);
      final url = await runner.start(
        projectConfig.forDirectory(
          app.data!,
          port: await projectConfig.portFor(app.data!),
        ),
      );
      if (!runner.isRunning) {
        throw StateError('Flutter Web exited before the preview connected.');
      }
      // The designer may have been used during the start, before the preview
      // was watching for changes.
      if (_screenOf(app.data!) != built) await runner.hotReload();
      // Another project may have been opened meanwhile; its start is queued.
      if (projectService.projectDirectory == project) {
        previewUrl = url.toString();
      }
    } catch (error, stackTrace) {
      previewError = '$error\n$stackTrace';
    } finally {
      isStarting = false;
      notifyListeners();
    }
  }

  String _screenOf(String app) {
    final file = File('$app/assets/screen.json');
    return file.existsSync() ? file.readAsStringSync() : '';
  }

  Future<void> hotReloadOrStart() async {
    if (previewUrl == null) {
      await start();
      return;
    }

    try {
      await runner.hotReload();
      previewError = null;
    } catch (error, stackTrace) {
      previewError = '$error\n$stackTrace';
    }
    notifyListeners();
  }

  void _handleRunnerEvent(AppPreviewRunnerEvent event) {
    switch (event) {
      case AppPreviewProcessExited(:final exitCode, :final output):
        previewUrl = null;
        previewError = output.isEmpty
            ? 'Flutter Web preview exited with code $exitCode.'
            : 'Flutter Web preview exited with code $exitCode.\n\n$output';
      case AppPreviewRunnerFailure(:final message):
        previewError = message;
    }
    notifyListeners();
  }

  @override
  void dispose() {
    _runnerEvents?.cancel();
    unawaited(runner.stop());
    super.dispose();
  }
}
