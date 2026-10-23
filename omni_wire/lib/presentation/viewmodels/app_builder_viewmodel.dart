import 'dart:async';
import 'dart:io';

import 'package:flutter/widgets.dart';
import 'package:omni_wire/core/services/app_preview_compiler_service.dart';
import 'package:omni_wire/core/services/app_preview_source_config.dart';

class AppBuilderViewModel extends ChangeNotifier {
  AppBuilderViewModel({required this.compiler, required this.sourceConfig});

  final AppPreviewCompilerService compiler;
  final AppPreviewSourceConfig sourceConfig;

  Widget? preview;
  Object? compilationError;
  StackTrace? compilationStackTrace;
  bool isCompiling = false;
  StreamSubscription<FileSystemEvent>? _sourceWatcher;
  Timer? _compileDebounce;

  void start() {
    compilePreview();
    _sourceWatcher = compiler
        .watchSource(sourceConfig)
        .listen(
          (event) {
            if (!event.path.endsWith('.dart')) {
              return;
            }
            _compileDebounce?.cancel();
            _compileDebounce = Timer(
              const Duration(milliseconds: 350),
              compilePreview,
            );
          },
          onError: (Object error, StackTrace stackTrace) {
            compilationError = error;
            compilationStackTrace = stackTrace;
            notifyListeners();
          },
        );
  }

  void compilePreview() {
    isCompiling = true;
    compilationError = null;
    compilationStackTrace = null;
    notifyListeners();

    try {
      preview = compiler.compile(sourceConfig);
    } catch (error, stackTrace) {
      preview = null;
      compilationError = error;
      compilationStackTrace = stackTrace;
    } finally {
      isCompiling = false;
      notifyListeners();
    }
  }

  @override
  void dispose() {
    _compileDebounce?.cancel();
    _sourceWatcher?.cancel();
    super.dispose();
  }
}
