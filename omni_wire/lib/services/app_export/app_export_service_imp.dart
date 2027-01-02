import 'dart:convert';
import 'dart:io';
import 'dart:math';
import 'dart:ui' as ui;

import 'package:archive/archive.dart';
import 'package:omni_wire/domain/entities/app_export_settings.dart';
import 'package:omni_wire/domain/entities/code_block.dart';
import 'package:omni_wire/domain/entities/result.dart';
import 'package:omni_wire/domain/entities/room.dart';
import 'package:omni_wire/domain/models/app_export_settings_model.dart';
import 'package:omni_wire/services/app_export/app_export_service.dart';
import 'package:omni_wire/services/app_project/app_project_service.dart';
import 'package:omni_wire/services/app_project/app_project_service_imp.dart';
import 'package:omni_wire/services/toolchain/toolchain.dart';

/// Runs Flutter in [folder]; gives its exit code.
typedef FlutterRun = Future<int> Function(
  List<String> arguments,
  String folder,
  void Function(String line) onLog,
);

class AppExportServiceImp implements AppExportService {
  AppExportServiceImp(this.apps, {Toolchain? toolchain, FlutterRun? run})
    : toolchain = toolchain ?? Toolchain.instance {
    _run = run ?? _flutter;
  }

  final AppProjectService apps;
  final Toolchain toolchain;
  late final FlutterRun _run;

  /// Built output and this computer's paths: none of it goes into the copy.
  static const _leftOut = {
    'build',
    '.dart_tool',
    '.gradle',
    'local.properties',
    'ephemeral',
    '.symlinks',
  };

  File _settings(String project) => File('$project/app_export.json');

  @override
  Result<AppExportSettings> load(String projectDirectory) {
    try {
      final file = _settings(projectDirectory);
      if (file.existsSync()) {
        return Result(
          AppExportSettingsModel.fromJson(
            jsonDecode(file.readAsStringSync()) as Map<String, dynamic>,
          ),
          false,
          '',
        );
      }
      final folder = Directory(projectDirectory).absolute.uri.pathSegments
          .lastWhere((part) => part.isNotEmpty);
      return Result(
        AppExportSettings(
          name: folder,
          appId: 'com.example.${AppProjectServiceImp.packageName(folder)}',
        ),
        false,
        '',
      );
    } catch (error) {
      return Result(null, true, 'Could not read the export settings: $error');
    }
  }

  @override
  Result<bool> save(String projectDirectory, AppExportSettings settings) {
    try {
      _settings(
        projectDirectory,
      ).writeAsStringSync(jsonEncode(AppExportSettingsModel.toJson(settings)));
      return const Result(true, false, '');
    } catch (error) {
      return Result(false, true, 'Could not save the export settings: $error');
    }
  }

  @override
  String? unavailable(AppTarget target) => switch (target) {
    AppTarget.web => null,
    // shortcut: Flutter's own check names a missing build tool when it fails.
    AppTarget.linux => Platform.isLinux ? null : 'Needs a Linux computer.',
    AppTarget.android =>
      toolchain.android.ready.existsSync()
          ? null
          : 'Install the Android tools in Settings → Tools first.',
    AppTarget.windows =>
      Platform.isWindows
          ? 'Not supported yet.'
          : 'Needs a Windows computer with Visual Studio.',
    AppTarget.mac || AppTarget.ios =>
      Platform.isMacOS ? 'Not supported yet.' : 'Needs a Mac with Xcode.',
  };

  @override
  Future<Result<String>> export(
    String projectDirectory,
    List<Room> rooms,
    CodeBlock? appearance,
    AppExportSettings settings,
    AppTarget target,
    String folder, {
    required void Function(String line) onLog,
  }) async {
    if (settings.problem ?? unavailable(target) case final problem?) {
      return Result(null, true, problem);
    }
    Directory? work;
    try {
      final app = await apps.ensureApp(projectDirectory);
      if (app.error) return Result(null, true, app.errorMessage);

      work = Directory.systemTemp.createTempSync('omni-app-');
      final copy = Directory('${work.path}/app');
      _copy(Directory(app.data!), copy);

      final screen = apps.writeScreen(copy.path, rooms, appearance);
      if (screen.error) return Result(null, true, screen.errorMessage);
      final login = apps.writeLogin(copy.path, null, '', '');
      if (login.error) return Result(null, true, login.errorMessage);

      await _introduce(copy.path, settings, target);
      if (target == AppTarget.android) {
        await _sign(copy.path, projectDirectory, settings);
      }
      // A browser trusts only what is installed on its own computer.
      if (target != AppTarget.web) _trust(copy.path, projectDirectory);

      final code = await _run(
        [
          'build',
          switch (target) {
            AppTarget.web => 'web',
            AppTarget.android => 'apk',
            _ => 'linux',
          },
          '--release',
          '--build-name=${settings.version}',
          '--build-number=${settings.build}',
          // The app is often used where there is no internet.
          if (target == AppTarget.web) '--no-web-resources-cdn',
        ],
        copy.path,
        onLog,
      );
      if (code != 0) {
        return const Result(null, true, 'The build failed; see the log.');
      }
      return Result(
        await _pack(copy.path, settings, target, folder),
        false,
        '',
      );
    } on StateError catch (error) {
      return Result(null, true, error.message);
    } catch (error) {
      return Result(null, true, 'Could not export the app: $error');
    } finally {
      try {
        work?.deleteSync(recursive: true);
      } catch (_) {
        // Left for the system to clear; it holds no login.
      }
    }
  }

  void _copy(Directory from, Directory to) {
    to.createSync(recursive: true);
    for (final entry in from.listSync(followLinks: false)) {
      final name = entry.path.substring(from.path.length + 1);
      if (_leftOut.contains(name)) continue;
      if (entry is Directory) {
        _copy(entry, Directory('${to.path}/$name'));
      } else if (entry is File) {
        entry.copySync('${to.path}/$name');
      }
    }
  }

  /// Writes the app's name, ID and icon into the copy's platform files.
  Future<void> _introduce(
    String app,
    AppExportSettings settings,
    AppTarget target,
  ) async {
    final name = settings.name.trim();
    void set(String file, String before, String value, String after) {
      final found = File('$app/$file');
      final text = found.existsSync() ? found.readAsStringSync() : '';
      final pattern = RegExp('($before)[^"<]*($after)');
      if (!pattern.hasMatch(text)) {
        throw StateError('The app\'s $file is not as expected.');
      }
      found.writeAsStringSync(
        text.replaceAllMapped(pattern, (m) => '${m[1]}$value${m[2]}'),
      );
    }

    final icons = <String, int>{};
    switch (target) {
      case AppTarget.web:
        set('web/index.html', '<title>', name, '</title>');
        set(
          'web/index.html',
          'apple-mobile-web-app-title" content="',
          name,
          '"',
        );
        set('web/manifest.json', '"name": "', name, '"');
        set('web/manifest.json', '"short_name": "', name, '"');
        icons['web/favicon.png'] = 32;
        for (final size in [192, 512]) {
          icons['web/icons/Icon-$size.png'] = size;
          icons['web/icons/Icon-maskable-$size.png'] = size;
        }
      case AppTarget.linux:
        set(
          'linux/CMakeLists.txt',
          r'set\(BINARY_NAME "',
          AppProjectServiceImp.packageName(name),
          '"',
        );
        set(
          'linux/CMakeLists.txt',
          r'set\(APPLICATION_ID "',
          settings.appId,
          '"',
        );
        set(
          'linux/runner/my_application.cc',
          r'_set_title\([a-z_]+, "',
          name,
          '"',
        );
      case AppTarget.android:
        const main = 'android/app/src/main';
        set(
          'android/app/build.gradle.kts',
          'applicationId = "',
          settings.appId,
          '"',
        );
        set('$main/AndroidManifest.xml', 'android:label="', name, '"');
        // An app without it cannot reach the broker.
        final manifest = File('$app/$main/AndroidManifest.xml');
        final text = manifest.readAsStringSync();
        if (!text.contains('android.permission.INTERNET')) {
          manifest.writeAsStringSync(
            text.replaceFirst(
              '<application',
              '<uses-permission android:name="android.permission.INTERNET"/>\n'
                  '    <application',
            ),
          );
        }
        for (final MapEntry(key: density, value: size) in const {
          'mdpi': 48,
          'hdpi': 72,
          'xhdpi': 96,
          'xxhdpi': 144,
          'xxxhdpi': 192,
        }.entries) {
          icons['$main/res/mipmap-$density/ic_launcher.png'] = size;
        }
      // A Linux program file carries no icon.
      default:
        break;
    }
    if (settings.iconPath.isNotEmpty) await _icons(app, settings, icons);
  }

  Future<void> _icons(
    String app,
    AppExportSettings settings,
    Map<String, int> sizes,
  ) async {
    final bytes = File(settings.iconPath).readAsBytesSync();
    for (final MapEntry(key: file, value: size) in sizes.entries) {
      final codec = await ui.instantiateImageCodec(bytes);
      final original = (await codec.getNextFrame()).image;
      if (original.width != original.height) {
        throw StateError('Choose a square PNG for the icon.');
      }
      final small = await (await ui.instantiateImageCodec(
        bytes,
        targetWidth: size,
        targetHeight: size,
      )).getNextFrame();
      final png = await small.image.toByteData(format: ui.ImageByteFormat.png);
      File('$app/$file').writeAsBytesSync(png!.buffer.asUint8List());
    }
  }

  /// Signs the APK with the project's own key, made once. A phone accepts an
  /// update only when it is signed with the same one.
  Future<void> _sign(
    String app,
    String project,
    AppExportSettings settings,
  ) async {
    final folder = Directory('${Directory(project).absolute.path}/signing');
    final key = File('${folder.path}/app.p12');
    final password = File('${folder.path}/password');
    if (key.existsSync() != password.existsSync()) {
      throw StateError(
        'signing/ has only half of the key. Restore app.p12 and password from '
        'your backup.',
      );
    }
    if (!key.existsSync()) {
      folder.createSync();
      File('${folder.path}/.gitignore').writeAsStringSync('*\n');
      final random = Random.secure();
      password.createSync();
      await _private(password);
      password.writeAsStringSync(
        base64Url.encode(List.generate(24, (_) => random.nextInt(256))),
      );
      final made = await Process.run(
        toolchain.require(toolchain.android.keytool),
        [
          '-genkeypair',
          ...['-keystore', key.path, '-storetype', 'PKCS12', '-alias', 'app'],
          ...['-keyalg', 'RSA', '-keysize', '2048', '-validity', '10000'],
          ...['-dname', 'CN=${settings.appId}'],
          // Read from the file, so it is not in the process list.
          ...['-storepass:file', password.path],
        ],
        environment: toolchain.androidEnvironment,
      );
      if (made.exitCode != 0) {
        password.deleteSync();
        throw StateError('Could not make the signing key: ${made.stderr}');
      }
      await _private(key);
    }
    // Gradle takes forward slashes on Windows too.
    String gradlePath(File file) => file.path.replaceAll(r'\', '/');
    if (RegExp(r'["$]').hasMatch(folder.path)) {
      throw StateError('Move the project to a folder without " or \$.');
    }
    final gradle = File('$app/android/app/build.gradle.kts');
    final text = gradle.readAsStringSync();
    const debug = 'signingConfig = signingConfigs.getByName("debug")';
    if (!text.contains(debug) || !text.contains('    buildTypes {')) {
      throw StateError('The app\'s build.gradle.kts is not as expected.');
    }
    final secret = 'file("${gradlePath(password)}").readText()';
    gradle.writeAsStringSync(
      text
          .replaceFirst(
            debug,
            'signingConfig = signingConfigs.getByName("app")',
          )
          .replaceFirst('    buildTypes {', '''
    signingConfigs {
        create("app") {
            storeFile = file("${gradlePath(key)}")
            storePassword = $secret
            keyAlias = "app"
            keyPassword = $secret
        }
    }

    buildTypes {'''),
    );
  }

  Future<void> _private(File file) async {
    if (!Platform.isWindows) await Process.run('chmod', ['600', file.path]);
  }

  /// Lets the app accept the certificate this project signed for its broker.
  void _trust(String app, String project) {
    final authority = File('$project/broker/certs/ca.crt');
    final client = File('$app/lib/mqtt/client_io.dart');
    if (!authority.existsSync() || !client.existsSync()) return;
    final pem = authority.readAsStringSync();
    // Only the public certificate may ever be built into an app.
    if (pem.contains('PRIVATE KEY') || pem.contains("'")) {
      throw StateError('broker/certs/ca.crt is not a certificate.');
    }
    final code = client.readAsStringSync();
    final start = RegExp(r'MqttServerClient\.withPort\(');
    if (!code.contains('MqttClient createClient(') || !code.contains(start)) {
      throw StateError('The app\'s client_io.dart is not as expected.');
    }
    client.writeAsStringSync(
      "import 'dart:convert';\n"
      "import 'dart:io';\n"
      '${code.replaceFirst('MqttClient createClient(', 'MqttClient _client(')}\n'
      '''
MqttClient createClient(String url, String clientId, int port) {
  HttpOverrides.global = _Trust();
  return _client(url, clientId, port);
}

/// The system's authorities, and this project's own.
class _Trust extends HttpOverrides {
  @override
  HttpClient createHttpClient(SecurityContext? context) =>
      super.createHttpClient(
        SecurityContext(withTrustedRoots: true)
          ..setTrustedCertificatesBytes(utf8.encode(_authority)),
      );
}

const _authority = \'\'\'
$pem\'\'\';
''',
    );
  }

  Future<String> _pack(
    String app,
    AppExportSettings settings,
    AppTarget target,
    String folder,
  ) async {
    final name =
        '${AppProjectServiceImp.packageName(settings.name)}-'
        '${settings.version}';
    if (target == AppTarget.android) {
      return File('$app/build/app/outputs/flutter-apk/app-release.apk')
          .copySync('$folder/$name.apk')
          .path;
    }
    if (target == AppTarget.web) {
      final built = Directory('$app/build/web');
      final archive = Archive();
      for (final file in built.listSync(recursive: true).whereType<File>()) {
        final bytes = file.readAsBytesSync();
        archive.addFile(
          ArchiveFile(
            // A zip's names use forward slashes, on Windows too.
            file.path.substring(built.path.length + 1).replaceAll(r'\', '/'),
            bytes.length,
            bytes,
          ),
        );
      }
      final zip = File('$folder/$name-web.zip')
        ..writeAsBytesSync(ZipEncoder().encode(archive));
      return zip.path;
    }
    // tar, unlike the zip, keeps the program runnable.
    final bundle = Directory('$app/build/linux')
        .listSync()
        .map((arch) => Directory('${arch.path}/release/bundle'))
        .firstWhere((bundle) => bundle.existsSync());
    final arch = bundle.parent.parent.uri.pathSegments.lastWhere(
      (part) => part.isNotEmpty,
    );
    final renamed = bundle.renameSync('${bundle.parent.path}/$name');
    final path = '$folder/$name-linux-$arch.tar.gz';
    final packed = await Process.run('tar', [
      '-czf',
      path,
      '-C',
      renamed.parent.path,
      name,
    ]);
    if (packed.exitCode != 0) {
      throw StateError('Could not pack the app: ${packed.stderr}');
    }
    return path;
  }

  Future<int> _flutter(
    List<String> arguments,
    String folder,
    void Function(String line) onLog,
  ) async {
    final process = await Process.start(
      toolchain.require(toolchain.flutter),
      arguments,
      workingDirectory: folder,
      environment: arguments.contains('apk')
          ? toolchain.androidEnvironment
          : toolchain.environment,
      runInShell: Platform.isWindows,
    );
    Future<void> log(Stream<List<int>> stream) => stream
        .transform(const Utf8Decoder(allowMalformed: true))
        .transform(const LineSplitter())
        .forEach(onLog);
    await Future.wait([log(process.stdout), log(process.stderr)]);
    return process.exitCode;
  }
}
