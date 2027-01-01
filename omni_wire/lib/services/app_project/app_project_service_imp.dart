import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:omni_wire/domain/entities/code_block.dart';
import 'package:omni_wire/domain/entities/result.dart';
import 'package:omni_wire/domain/entities/room.dart';
import 'package:omni_wire/domain/models/code_block_model.dart';
import 'package:omni_wire/services/app_previewer/app_preview_project_config.dart';
import 'package:omni_wire/services/app_project/app_project_service.dart';
import 'package:omni_wire/services/app_project/control_folders.dart';
import 'package:omni_wire/services/toolchain/toolchain.dart';

class AppProjectServiceImp implements AppProjectService {
  AppProjectServiceImp(this.config);

  /// Its project directory is the template every app starts from.
  final AppPreviewProjectConfig config;

  /// Dart keywords, the template's dependencies and the project's own entries.
  static const _taken = {
    'assert', 'break', 'case', 'catch', 'class', 'const', 'continue',
    'default', 'do', 'else', 'enum', 'extends', 'false', 'final', 'finally',
    'for', 'if', 'in', 'is', 'new', 'null', 'rethrow', 'return', 'super',
    'switch', 'this', 'throw', 'true', 'try', 'var', 'void', 'while', 'with',
    'flutter', 'flutter_test', 'flutter_lints', 'cupertino_icons', 'yaru',
    'material_ui', 'state_shell', 'mqtt_client', 'shared_preferences', 'test',
    'sketch', 'state', 'broker', //
  };

  /// [name] turned into a valid Dart package name.
  static String packageName(String name) {
    final cleaned = name
        .toLowerCase()
        .replaceAll(RegExp('[^a-z0-9]+'), '_')
        .replaceAll(RegExp(r'^_|_$'), '');
    if (cleaned.isEmpty) return 'app';
    return cleaned.startsWith(RegExp('[0-9]')) || _taken.contains(cleaned)
        ? 'app_$cleaned'
        : cleaned;
  }

  @override
  Future<Result<String>> ensureApp(String projectDirectory) async {
    final project = Directory(projectDirectory).absolute;
    final existing = findApp(projectDirectory);
    if (existing != null) {
      try {
        // A control added to the app by hand is drawn once it is listed.
        _writeRegistry(existing);
      } catch (error) {
        return Result(null, true, 'Could not list the controls: $error');
      }
      return Result(existing, false, '');
    }
    final name = packageName(
      project.uri.pathSegments.lastWhere((part) => part.isNotEmpty),
    );
    final app = Directory('${project.path}/$name');
    // Built aside and renamed last, so a failure leaves no half-made app.
    final draft = Directory('${project.path}/.${name}_new');
    try {
      final template = config.resolveProjectDirectory().path;
      final pubspec = File('$template/pubspec.yaml').readAsStringSync();
      final namePattern = RegExp(r'^name:\s*(\S+)', multiLine: true);
      final templateName = namePattern.firstMatch(pubspec)!.group(1)!;

      if (draft.existsSync()) draft.deleteSync(recursive: true);
      final created = await Process.run(
        Toolchain.instance.require(config.flutterExecutable),
        ['create', '--no-pub', '--project-name', name, draft.path],
        environment: Toolchain.instance.environment,
        runInShell: Platform.isWindows,
      );
      if (created.exitCode != 0) {
        return Result(null, true, 'flutter create failed: ${created.stderr}');
      }

      // The counter test it writes does not fit the template.
      final sampleTest = File('${draft.path}/test/widget_test.dart');
      if (sampleTest.existsSync()) sampleTest.deleteSync();
      Directory('${draft.path}/lib').deleteSync(recursive: true);
      for (final entry in [
        for (final folder in ['lib', 'assets'])
          if (Directory('$template/$folder').existsSync())
            ...Directory('$template/$folder').listSync(recursive: true),
      ]) {
        if (entry is! File) continue;
        final target = File(
          '${draft.path}${entry.path.substring(template.length)}',
        )..parent.createSync(recursive: true);
        if (entry.path.endsWith('.dart')) {
          target.writeAsStringSync(
            entry.readAsStringSync().replaceAll(
              'package:$templateName/',
              'package:$name/',
            ),
          );
        } else {
          entry.copySync(target.path);
        }
      }
      File('${draft.path}/pubspec.yaml')
          .writeAsStringSync(pubspec.replaceFirst(namePattern, 'name: $name'));
      for (final file in ['pubspec.lock', 'analysis_options.yaml']) {
        final source = File('$template/$file');
        if (source.existsSync()) source.copySync('${draft.path}/$file');
      }
      // Names with no Latin letters all become `app`; topics must still differ.
      _nameDevice(
        File('${draft.path}/assets/screen.json'),
        name == 'app' ? 'app_${Random().nextInt(1 << 24)}' : name,
      );
      _allowNetwork(
        File('${draft.path}/android/app/src/main/AndroidManifest.xml'),
      );
      draft.renameSync(app.path);
      return Result(app.path, false, '');
    } catch (error) {
      return Result(null, true, 'Could not create the app: $error');
    } finally {
      if (draft.existsSync()) draft.deleteSync(recursive: true);
    }
  }

  @override
  String? findApp(String projectDirectory) {
    final project = Directory(projectDirectory).absolute;
    if (!project.existsSync()) return null;
    // An app made earlier stays the app, even if the project folder was renamed.
    for (final folder in project.listSync().whereType<Directory>()) {
      final hidden = folder.uri.pathSegments
          .lastWhere((part) => part.isNotEmpty)
          .startsWith('.');
      if (!hidden && File('${folder.path}/pubspec.yaml').existsSync()) {
        return folder.path;
      }
    }
    return null;
  }

  @override
  Result<String> deviceName(String projectDirectory) {
    try {
      final app = findApp(projectDirectory)!;
      final screen = jsonDecode(
        File('$app/assets/screen.json').readAsStringSync(),
      ) as Map<String, dynamic>;
      return Result(screen['device'] as String, false, '');
    } catch (_) {
      return const Result(
        null,
        true,
        'This project has no app yet. Open App Builder once.',
      );
    }
  }

  @override
  Result<Map<String, List<CodeBlock>>> controlTriggers(String appDirectory) {
    try {
      return Result(
        {
          for (final kind in readControls(appDirectory))
            kind['name'] as String: [
              for (final trigger in kind['triggers'] as List<dynamic>? ?? [])
                CodeBlockModel.fromJson(trigger as Map<String, dynamic>)
                    .toEntity(),
            ],
        },
        false,
        '',
      );
    } catch (error) {
      return Result(null, true, 'Could not read the control triggers: $error');
    }
  }

  @override
  Result<List<CodeBlock>> controlTypes(String appDirectory) {
    try {
      _writeRegistry(appDirectory);
      final app = File('$appDirectory/assets/control_types.json')
          .readAsStringSync();
      return Result(
        [
          for (final type in [
            ...readControls(appDirectory),
            ...jsonDecode(app) as List<dynamic>,
          ])
            CodeBlockModel.fromJson(type as Map<String, dynamic>).toEntity(),
        ],
        false,
        '',
      );
    } catch (error) {
      return Result(
        null,
        true,
        'This app has no readable list of controls: $error',
      );
    }
  }

  /// Lists the app's own control folders, so that the app can draw them.
  void _writeRegistry(String app) {
    final registry = '$app/lib/controls/registry.dart';
    // The template's own is kept by hand, and older apps have none.
    if (!File(registry).existsSync() ||
        FileSystemEntity.identicalSync(
          config.resolveProjectDirectory().path,
          app,
        )) {
      return;
    }
    writeIfChanged(registry, registryOf(app));
  }

  /// Files beside the control folders, used by all of them.
  static const _shared = 'shared parts';

  /// The template's control files that differ in [app], by control. The list
  /// of controls is left out: each app's is written from its own folders.
  Map<String, Map<String, String>> _updates(String app) {
    final template = config.resolveProjectDirectory().path;
    final from = 'package:${dartPackage(template)}/';
    final to = 'package:${dartPackage(app)}/';

    const controls = '/lib/controls/';
    final updates = <String, Map<String, String>>{};
    for (final file in Directory(
      '$template$controls',
    ).listSync(recursive: true).whereType<File>()) {
      final inside = file.path.substring(file.path.indexOf(controls) + 14);
      if (inside == 'registry.dart') continue;
      final target = File('$app$controls$inside');
      final text = file.readAsStringSync().replaceAll(from, to);
      if (target.existsSync() && target.readAsStringSync() == text) continue;
      final control = inside.contains('/') ? inside.split('/').first : _shared;
      (updates[control] ??= {})[target.path] = text;
    }
    return updates;
  }

  @override
  Result<List<String>> controlsToReplace(String appDirectory) {
    try {
      return Result(
        [
          for (final MapEntry(key: control, value: files) in _updates(
            appDirectory,
          ).entries)
            if (control != _shared &&
                !builtInControls.contains(control) &&
                files.keys.any((path) => File(path).existsSync()))
              control,
        ],
        false,
        '',
      );
    } catch (error) {
      return Result(null, true, 'Could not compare the controls: $error');
    }
  }

  @override
  Result<List<String>> updateControls(String appDirectory) {
    try {
      // shortcut: control files only; a control needing a new package needs a
      // new project, add the package too when one does.
      final updates = _updates(appDirectory);
      for (final files in updates.values) {
        files.forEach(writeIfChanged);
      }
      _writeRegistry(appDirectory);
      return Result([...updates.keys], false, '');
    } catch (error) {
      return Result(null, true, 'Could not update the controls: $error');
    }
  }

  @override
  Result<bool> writeScreen(
    String appDirectory,
    List<Room> rooms, [
    CodeBlock? appearance,
  ]) {
    try {
      final file = File('$appDirectory/assets/screen.json');
      // An app made before the designer reads no screen file.
      if (!file.existsSync()) return const Result(false, false, '');
      final old = file.readAsStringSync();
      final before = jsonDecode(old) as Map<String, dynamic>;
      final next = jsonEncode({
        // Kept: the broker login is allowed these topics only.
        'device': before['device'],
        if (before['login'] != null) 'login': before['login'],
        if (appearance != null)
          'app': {
            for (final setting in appearance.selections)
              setting.replace: setting.value,
          },
        'rooms': [
          for (final room in rooms)
            {
              'name': room.name,
              'controls': [
                for (final control in room.controls)
                  {
                    'id': control.name,
                    'type': controlType(control),
                    for (final setting in control.selections)
                      setting.replace: setting.value,
                  },
              ],
            },
        ],
      });
      // An unchanged file would still restart the preview.
      if (next != old) file.writeAsStringSync(next);
      return const Result(true, false, '');
    } catch (error) {
      return Result(false, true, 'Could not update the app: $error');
    }
  }

  @override
  Result<bool> writeLogin(
    String appDirectory,
    String? address,
    String username,
    String password,
  ) {
    try {
      final file = File('$appDirectory/assets/screen.json');
      if (!file.existsSync()) return const Result(false, false, '');
      final old = file.readAsStringSync();
      final json = jsonDecode(old) as Map<String, dynamic>..remove('login');
      if (address != null) {
        json['login'] = {
          'address': address,
          'username': username,
          'password': password,
        };
      }
      final next = jsonEncode(json);
      if (next != old) file.writeAsStringSync(next);
      return const Result(true, false, '');
    } catch (error) {
      return Result(false, true, 'Could not update the app: $error');
    }
  }

  /// The app publishes under its own name, not the template's.
  void _nameDevice(File screen, String name) {
    if (!screen.existsSync()) return;
    final json = jsonDecode(screen.readAsStringSync()) as Map<String, dynamic>;
    screen.writeAsStringSync(jsonEncode({...json, 'device': name}));
  }

  /// Release builds for Android cannot reach the network without it, and the
  /// template's own platform folders are not copied.
  void _allowNetwork(File manifest) {
    if (!manifest.existsSync()) return;
    manifest.writeAsStringSync(
      manifest.readAsStringSync().replaceFirst(
        '<application',
        '<uses-permission android:name="android.permission.INTERNET"/>\n'
            '    <application',
      ),
    );
  }
}
