import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart';
import 'package:omni_wire/domain/entities/result.dart';
import 'package:omni_wire/domain/entities/tool.dart';
import 'package:omni_wire/services/toolchain/toolchain_service.dart';

class ToolchainViewmodel extends ChangeNotifier {
  ToolchainViewmodel(this.service, {required this.inUse});

  final ToolchainService service;

  /// Whether a tool is running now, and so must not be replaced.
  final bool Function() inUse;

  bool busy = false;
  final log = <String>[];

  String get folder => service.folder;

  Map<Tool, String?> get installed => service.installed();

  bool get complete => service.complete;

  /// Whether everything needed to build is there.
  bool get ready => complete && !installed.values.contains(null);

  Future<Result<bool>> chooseFolder() async {
    final folder = await FilePicker.pickDirectory(
      dialogTitle: 'Folder for OmniWire\'s tools',
    );
    return folder == null
        ? const Result(false, false, '')
        : setFolder(folder.toFilePath());
  }

  Result<bool> setFolder(String? folder) {
    if (busy || inUse()) {
      return const Result(false, true, 'The tools are in use. Try later.');
    }
    final result = service.setFolder(folder);
    if (!result.error) log.clear();
    notifyListeners();
    return result;
  }

  bool get androidReady => service.androidReady;

  /// Call only once the user has accepted Google's licence.
  Future<Result<bool>> installAndroid() =>
      _install(() => service.installAndroid(onLog: _onLog));

  Future<Result<bool>> update() =>
      _install(() => service.update(onLog: _onLog));

  /// Our own percentages, and the bar sdkmanager draws.
  static final _progress = RegExp(r'^\s*(\[[= ]*\]\s*)?\d+%');

  void _onLog(String line) {
    // A newer reading takes the place of the last one.
    if (_progress.hasMatch(line) &&
        log.isNotEmpty &&
        _progress.hasMatch(log.last)) {
      log.removeLast();
    }
    log.add(line);
    if (log.length > 12) log.removeAt(0);
    notifyListeners();
  }

  Future<Result<bool>> _install(Future<Result<bool>> Function() run) async {
    if (busy) return const Result(false, true, 'It is already running.');
    if (inUse()) {
      return const Result(
        false,
        true,
        'Stop the app preview and wait for the firmware build first.',
      );
    }
    busy = true;
    log.clear();
    notifyListeners();
    final result = await run();
    busy = false;
    notifyListeners();
    return result;
  }
}
