import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'app_preview_project_config.dart';

import 'package:omni_wire/services/toolchain/toolchain.dart';

sealed class AppPreviewRunnerEvent {
  const AppPreviewRunnerEvent();
}

class AppPreviewProcessExited extends AppPreviewRunnerEvent {
  const AppPreviewProcessExited(this.exitCode, this.output);

  final int exitCode;
  final String output;
}

class AppPreviewRunnerFailure extends AppPreviewRunnerEvent {
  const AppPreviewRunnerFailure(this.message);

  final String message;
}

class AppPreviewRunnerService {
  final StreamController<AppPreviewRunnerEvent> _events =
      StreamController<AppPreviewRunnerEvent>.broadcast();
  final List<String> _recentOutput = [];

  Process? _process;
  StreamSubscription<String>? _stdoutSubscription;
  StreamSubscription<String>? _stderrSubscription;
  StreamSubscription<FileSystemEvent>? _sourceSubscription;
  StreamSubscription<FileSystemEvent>? _assetSubscription;
  Timer? _reloadDebounce;
  bool _stopping = false;

  Stream<AppPreviewRunnerEvent> get events => _events.stream;
  String get recentOutput => _recentOutput.join('\n');
  bool get isRunning => _process != null;

  Future<Uri> start(AppPreviewProjectConfig config) async {
    if (_process != null) {
      throw StateError('The app preview process is already running.');
    }

    final projectDirectory = config.resolveProjectDirectory();
    _validateProject(projectDirectory, config);
    _recentOutput.clear();
    final executable = Toolchain.instance.require(config.flutterExecutable);
    if (executable == Toolchain.instance.flutter) {
      forgetOtherSdk(projectDirectory.path, Toolchain.instance.root);
    }

    final startup = Completer<Uri>();
    final process = await Process.start(
      executable,
      [
        'run',
        '--device-id',
        'web-server',
        '--web-hostname',
        config.webHost,
        if (config.webPort != null) ...['--web-port', '${config.webPort}'],
        '--target',
        config.target,
      ],
      workingDirectory: projectDirectory.path,
      environment: Toolchain.instance.environment,
      runInShell: Platform.isWindows,
    );
    _process = process;
    _stopping = false;
    _pidFile(projectDirectory.path)
      ..parent.createSync(recursive: true)
      ..writeAsStringSync('${process.pid}');
    _stdoutSubscription = process.stdout
        .transform(utf8.decoder)
        .transform(const LineSplitter())
        .listen(
          (line) => _handleOutput(line, config, startup),
          onError: (Object error, StackTrace stackTrace) {
            _failStartup(startup, error);
          },
        );
    _stderrSubscription = process.stderr
        .transform(utf8.decoder)
        .transform(const LineSplitter())
        .listen(
          (line) => _handleOutput(line, config, startup),
          onError: (Object error, StackTrace stackTrace) {
            _failStartup(startup, error);
          },
        );
    unawaited(_monitorProcess(process, startup));

    try {
      final url = await startup.future.timeout(config.startupTimeout);
      _watchProjectSources(projectDirectory, config);
      return url;
    } on TimeoutException {
      await stop();
      throw StateError(
        'Flutter Web did not start within ${config.startupTimeout}.${_outputDetails()}',
      );
    } catch (error) {
      await stop();
      rethrow;
    }
  }

  /// An app last built with another Flutter still lists that one's packages.
  /// Removed, `flutter run` writes the list again.
  static void forgetOtherSdk(String directory, String toolchain) {
    final packages = File('$directory/.dart_tool/package_config.json');
    if (!packages.existsSync()) return;
    final text = packages.readAsStringSync();
    if (!text.contains(
      Uri.directory('$toolchain/pub-cache')
          .toString()
          .replaceFirst(RegExp(r'/$'), ''),
    )) {
      packages.deleteSync();
    }
  }

  File _pidFile(String directory) =>
      File('$directory/.dart_tool/omniwire_preview.pid');

  /// Stops a server left over from an OmniWire that was killed. It would keep
  /// the app's port, and on another port the app forgets its saved login.
  // shortcut: Linux only (/proc), extend when OmniWire ships elsewhere.
  Future<void> stopLeftover(String directory) async {
    final file = _pidFile(directory);
    if (!file.existsSync()) return;
    final pid = int.tryParse(file.readAsStringSync());
    file.deleteSync();
    if (pid == null) return;
    // The number may belong to another program by now.
    try {
      if (!File('/proc/$pid/cmdline')
              .readAsStringSync()
              .contains('web-server') ||
          Link('/proc/$pid/cwd').targetSync() !=
              Directory(directory).resolveSymbolicLinksSync()) {
        return;
      }
    } on FileSystemException {
      return; // it has already gone
    }
    Process.killPid(pid);
    for (var i = 0; i < 50 && Directory('/proc/$pid/fd').existsSync(); i++) {
      await Future<void>.delayed(const Duration(milliseconds: 100));
    }
  }

  Future<void> hotReload() => _sendCommand('r');

  Future<void> hotRestart() => _sendCommand('R');

  Future<void> stop() async {
    _reloadDebounce?.cancel();
    _reloadDebounce = null;
    await _cancelWatchers();

    final process = _process;
    if (process == null) {
      await _cancelOutputSubscriptions();
      return;
    }

    _stopping = true;
    try {
      process.stdin.writeln('q');
      await process.stdin.flush();
    } on StateError {
      process.kill();
    }

    try {
      await process.exitCode.timeout(const Duration(seconds: 5));
    } on TimeoutException {
      process.kill();
      await process.exitCode;
    } finally {
      if (identical(_process, process)) {
        _process = null;
      }
      _stopping = false;
      await _cancelOutputSubscriptions();
    }
  }

  Future<void> _sendCommand(String command) async {
    final process = _process;
    if (process == null) {
      throw StateError('The app preview process is not running.');
    }

    process.stdin.writeln(command);
    await process.stdin.flush();
  }

  void _watchProjectSources(
    Directory projectDirectory,
    AppPreviewProjectConfig config,
  ) {
    final root = projectDirectory.path;
    _sourceSubscription = _watch(
      Directory('$root${Platform.pathSeparator}lib'),
      '.dart',
      config,
      hotReload,
    );
    // The app reads screen.json again on a hot reload.
    _assetSubscription = _watch(
      Directory('$root${Platform.pathSeparator}assets'),
      '.json',
      config,
      hotReload,
    );
  }

  StreamSubscription<FileSystemEvent>? _watch(
    Directory directory,
    String extension,
    AppPreviewProjectConfig config,
    Future<void> Function() apply,
  ) {
    if (!directory.existsSync()) {
      return null;
    }

    return directory
        .watch(recursive: true)
        .listen(
          (event) {
            if (!event.path.endsWith(extension)) {
              return;
            }
            _reloadDebounce?.cancel();
            _reloadDebounce = Timer(config.reloadDebounce, () {
              unawaited(_applyChange(apply));
            });
          },
          onError: (Object error, StackTrace stackTrace) {
            _events.add(
              AppPreviewRunnerFailure(
                'Could not watch preview source files: $error',
              ),
            );
          },
        );
  }

  Future<void> _applyChange(Future<void> Function() apply) async {
    try {
      await apply();
    } catch (error) {
      if (_process != null) {
        _events.add(
          AppPreviewRunnerFailure('Could not reload the preview: $error'),
        );
      }
    }
  }

  Future<void> _cancelWatchers() async {
    await _sourceSubscription?.cancel();
    await _assetSubscription?.cancel();
    _sourceSubscription = null;
    _assetSubscription = null;
  }

  Future<void> _monitorProcess(Process process, Completer<Uri> startup) async {
    final exitCode = await process.exitCode;
    // stop() cleans up itself, and a new process may start before this resumes.
    if (_stopping) {
      if (!startup.isCompleted) {
        startup.completeError(StateError('The preview was stopped.'));
      }
      return;
    }
    if (identical(_process, process)) {
      _process = null;
    }
    _reloadDebounce?.cancel();
    _reloadDebounce = null;
    await _cancelWatchers();
    await _cancelOutputSubscriptions();
    if (!startup.isCompleted) {
      startup.completeError(
        StateError(
          'Flutter Web exited with code $exitCode before the preview was ready.${_outputDetails()}',
        ),
      );
    } else {
      _events.add(AppPreviewProcessExited(exitCode, recentOutput));
    }
  }

  void _handleOutput(
    String line,
    AppPreviewProjectConfig config,
    Completer<Uri> startup,
  ) {
    _recentOutput.add(line);
    if (_recentOutput.length > 80) {
      _recentOutput.removeAt(0);
    }

    final match = RegExp(
      r'https?://(?:localhost|127\.0\.0\.1|0\.0\.0\.0|\[::1\]):\d+',
    ).firstMatch(line);
    if (match == null || startup.isCompleted) {
      return;
    }

    final reportedUrl = Uri.parse(match.group(0)!);
    final host = reportedUrl.host == '0.0.0.0'
        ? config.webHost
        : reportedUrl.host;
    startup.complete(
      Uri(scheme: reportedUrl.scheme, host: host, port: reportedUrl.port),
    );
  }

  void _failStartup(Completer<Uri> startup, Object error) {
    if (!startup.isCompleted) {
      startup.completeError(
        StateError('Could not read Flutter output: $error${_outputDetails()}'),
      );
    }
  }

  void _validateProject(
    Directory projectDirectory,
    AppPreviewProjectConfig config,
  ) {
    final webPort = config.webPort;
    if (webPort != null && (webPort < 1 || webPort > 65535)) {
      throw RangeError.range(webPort, 1, 65535, 'webPort');
    }
    if (!projectDirectory.existsSync()) {
      throw FileSystemException(
        'Configured preview project directory does not exist',
        projectDirectory.path,
      );
    }
    if (!File('${projectDirectory.path}${Platform.pathSeparator}pubspec.yaml')
        .existsSync()) {
      throw FileSystemException(
        'Configured preview directory is not a Flutter project (pubspec.yaml is missing)',
        projectDirectory.path,
      );
    }
    if (!Directory('${projectDirectory.path}${Platform.pathSeparator}web')
        .existsSync()) {
      throw FileSystemException(
        'Configured preview project has no web/ directory. Enable Flutter Web for this project.',
        projectDirectory.path,
      );
    }
    if (!File(
      '${projectDirectory.path}${Platform.pathSeparator}${config.target}',
    ).existsSync()) {
      throw FileSystemException(
        'Configured Flutter target file does not exist',
        '${projectDirectory.path}${Platform.pathSeparator}${config.target}',
      );
    }
  }

  String _outputDetails() {
    final output = recentOutput;
    return output.isEmpty ? '' : '\n\nFlutter output:\n$output';
  }

  Future<void> _cancelOutputSubscriptions() async {
    await _stdoutSubscription?.cancel();
    await _stderrSubscription?.cancel();
    _stdoutSubscription = null;
    _stderrSubscription = null;
  }
}
