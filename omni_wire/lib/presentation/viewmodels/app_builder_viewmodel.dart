import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:omni_wire/services/app_previewer/app_preview_project_config.dart';
import 'package:omni_wire/services/app_previewer/app_preview_runner_service.dart';

class AppBuilderViewModel extends ChangeNotifier {
  AppBuilderViewModel({required this.runner, required this.projectConfig});

  final AppPreviewRunnerService runner;
  final AppPreviewProjectConfig projectConfig;

  String? previewUrl;
  Object? previewError;
  bool isStarting = false;
  StreamSubscription<AppPreviewRunnerEvent>? _runnerEvents;

  Future<void> start() async {
    if (previewUrl != null || isStarting) {
      return;
    }
    _runnerEvents ??= runner.events.listen(_handleRunnerEvent);
    isStarting = true;
    previewError = null;
    notifyListeners();

    try {
      final url = await runner.start(projectConfig);
      if (!runner.isRunning) {
        throw StateError('Flutter Web exited before the preview connected.');
      }
      previewUrl = url.toString();
    } catch (error, stackTrace) {
      previewError = '$error\n$stackTrace';
    } finally {
      isStarting = false;
      notifyListeners();
    }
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
