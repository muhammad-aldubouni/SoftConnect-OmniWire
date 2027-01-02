import 'dart:convert';
import 'dart:io';

import 'package:omni_wire/core/user_config.dart';
import 'package:omni_wire/services/toolchain/android_tools.dart';
import 'package:omni_wire/services/toolchain/host.dart';
import 'package:omni_wire/services/boards/boards_service_imp.dart';

/// The folder with the IDE's own Flutter, Go and arduino-cli, and everything
/// they download. The machine's copies are not used.
class Toolchain {
  Toolchain([String? folder, File? settings, Host? host])
    : settings = settings ?? userConfigFile('toolchain-folder'),
      host = host ?? Host.current {
    root = _absolute(
      folder ??
          Platform.environment['OMNIWIRE_TOOLCHAIN'] ??
          _saved() ??
          defaultFolder,
    );
  }

  static final instance = Toolchain();

  /// The computer the tools are for.
  final Host host;

  /// Where a folder chosen in the settings is remembered.
  final File settings;

  late String root;

  static String get defaultFolder => defaultFor(Platform.resolvedExecutable);

  /// Next to the IDE's own program.
  static String defaultFor(String executable) {
    // Run from source, that is inside build/, which every build empties.
    final source = executable.indexOf(
      RegExp(r'[\\/]omni_wire[\\/]build[\\/](linux|windows|macos)[\\/]'),
    );
    if (source >= 0) return '${executable.substring(0, source)}/toolchain';
    // Not inside a Mac app's bundle, which an update of the app replaces.
    final bundle = executable.indexOf(RegExp(r'/[^/]+\.app/Contents/MacOS/'));
    return bundle >= 0
        ? '${executable.substring(0, bundle)}/toolchain'
        : '${File(executable).parent.path}/toolchain';
  }

  static String _absolute(String folder) =>
      Directory(folder).absolute.uri
          .normalizePath()
          .toFilePath()
          .replaceFirst(RegExp(r'[\\/]$'), '');

  String? _saved() {
    if (!settings.existsSync()) return null;
    final folder = settings.readAsStringSync().trim();
    return folder.isEmpty ? null : folder;
  }

  /// Marks a folder as ours, so that nothing else gets replaced.
  File get marker => File('$root/.omniwire-toolchain');

  /// Whether [folder] may hold the tools: a new or empty one, or one that
  /// already does. Updating replaces folders such as `go` inside it.
  static bool usable(String folder) {
    final directory = Directory(folder);
    return !directory.existsSync() ||
        directory.listSync().isEmpty ||
        File('$folder/.omniwire-toolchain').existsSync();
  }

  /// Moves to [folder], or back to the default when null. Nothing is copied.
  void use(String? folder) {
    final next = _absolute(folder ?? defaultFolder);
    if (!usable(next)) {
      throw StateError('Choose an empty folder, or one with OmniWire tools.');
    }
    if (folder == null) {
      if (settings.existsSync()) settings.deleteSync();
    } else {
      settings.parent.createSync(recursive: true);
      settings.writeAsStringSync(next);
    }
    root = next;
  }

  /// Set while the tools are being replaced.
  bool updating = false;

  String get flutter => _program('flutter/bin/flutter', '.bat');
  String get go => _program('go/bin/go', '.exe');
  String get arduinoCli => _program('arduino-cli/arduino-cli', '.exe');

  /// Windows reads `/x` after a program's name as an option.
  String _program(String path, String windows) => host.isWindows
      ? '$root/$path$windows'.replaceAll('/', r'\')
      : '$root/$path';

  AndroidPaths get android => AndroidPaths(root, host);

  /// For an Android build. Flutter's own settings are kept inside the folder
  /// too, or the machine's Android Studio would choose the SDK and Java.
  Map<String, String> get androidEnvironment {
    // Where Flutter looks for its settings, given the two variables below.
    File('$root/config/${host.isWindows ? '.flutter_settings' : 'settings'}')
      ..parent.createSync(recursive: true)
      ..writeAsStringSync(
        jsonEncode({'android-sdk': android.sdk, 'jdk-dir': android.javaHome}),
      );
    return {
      ...environment,
      'XDG_CONFIG_HOME': '$root/config',
      if (host.isWindows) 'APPDATA': '$root/config',
      'ANDROID_HOME': android.sdk,
      'ANDROID_SDK_ROOT': android.sdk,
      'ANDROID_USER_HOME': '$root/android/user',
      'JAVA_HOME': android.javaHome,
      'GRADLE_USER_HOME': '$root/gradle',
    };
  }

  /// Added to the environment of every tool, so none of them reads or writes
  /// its usual folders under the home directory.
  Map<String, String> get environment => {
    'PATH': [
      '$root/flutter/bin',
      '$root/go/bin',
      '$root/arduino-cli',
      Platform.environment['PATH'],
    ].join(host.isWindows ? ';' : ':'),
    'FLUTTER_ROOT': '$root/flutter',
    'FLUTTER_SUPPRESS_ANALYTICS': 'true',
    'PUB_CACHE': '$root/pub-cache',
    // Empty counts as unset: each Go then finds its own.
    'GOROOT': '',
    'GOPATH': '$root/gopath',
    'GOMODCACHE': '$root/gopath/pkg/mod',
    'GOCACHE': '$root/gocache',
    'GOENV': 'off',
    // Never fetch another Go on its own.
    'GOTOOLCHAIN': 'local',
    'ARDUINO_DIRECTORIES_DATA': '$root/arduino/data',
    'ARDUINO_DIRECTORIES_DOWNLOADS': '$root/arduino/downloads',
    'ARDUINO_DIRECTORIES_USER': '$root/arduino/user',
    'ARDUINO_BUILD_CACHE_PATH': '$root/arduino/cache',
    'ARDUINO_BOARD_MANAGER_ADDITIONAL_URLS': {
      for (final board in BoardsServiceImp.instance.all) ?board.indexUrl,
    }.join(','),
  };

  /// [executable], after checking that it is there if it is one of ours.
  String require(String executable) {
    if (updating) {
      throw StateError('The tools are being updated. Try again after it.');
    }
    final path = executable.replaceAll(r'\', '/');
    if (path.startsWith('${root.replaceAll(r'\', '/')}/') &&
        !File(executable).existsSync()) {
      throw StateError(
        '${path.split('/').last} is not installed. '
        'Open Settings → Tools and press Install.',
      );
    }
    return executable;
  }
}
