import 'dart:io';

import 'package:omni_wire/services/toolchain/toolchain.dart';

class AppPreviewProjectConfig {
  AppPreviewProjectConfig({
    String? projectDirectory,
    String? flutterExecutable,
    this.target = 'lib/main.dart',
    this.webHost = '127.0.0.1',
    this.webPort,
    this.startupTimeout = const Duration(minutes: 2),
    this.reloadDebounce = const Duration(milliseconds: 400),
  }) : projectDirectory =
           projectDirectory ??
           Platform.environment['OMNIWIRE_PREVIEW_PROJECT'] ??
           '../app_template',
       _flutterExecutable =
           flutterExecutable ??
           Platform.environment['OMNIWIRE_FLUTTER_EXECUTABLE'];

  final String projectDirectory;
  final String? _flutterExecutable;
  String get flutterExecutable =>
      _flutterExecutable ?? Toolchain.instance.flutter;
  final String target;
  final String webHost;
  final int? webPort;
  final Duration startupTimeout;
  final Duration reloadDebounce;

  AppPreviewProjectConfig forDirectory(
    String directory, {
    int? port,
    String? target,
  }) => AppPreviewProjectConfig(
    projectDirectory: directory,
    flutterExecutable: _flutterExecutable,
    target: target ?? this.target,
    webHost: webHost,
    webPort: port ?? webPort,
    startupTimeout: startupTimeout,
    reloadDebounce: reloadDebounce,
  );

  /// The same port for the same app every time, because the browser stores the
  /// app's saved login per port. Null when it is taken.
  Future<int?> portFor(String directory) async {
    // Not hashCode, which may differ from one run to the next.
    final port =
        42000 +
        directory.codeUnits.fold<int>(0, (sum, c) => (sum * 31 + c) % 2000);
    try {
      await (await ServerSocket.bind(webHost, port)).close();
      return port;
    } on SocketException {
      return null;
    }
  }

  Directory resolveProjectDirectory() => Directory(projectDirectory).absolute;
}
