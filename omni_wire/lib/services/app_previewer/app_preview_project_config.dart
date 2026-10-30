import 'dart:io';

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
           '../stav_app',
       flutterExecutable =
           flutterExecutable ??
           Platform.environment['OMNIWIRE_FLUTTER_EXECUTABLE'] ??
           'flutter';

  final String projectDirectory;
  final String flutterExecutable;
  final String target;
  final String webHost;
  final int? webPort;
  final Duration startupTimeout;
  final Duration reloadDebounce;

  Directory resolveProjectDirectory() => Directory(projectDirectory).absolute;
}
