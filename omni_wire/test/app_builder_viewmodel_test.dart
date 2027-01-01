import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:omni_wire/domain/entities/result.dart';
import 'package:omni_wire/presentation/viewmodels/app_builder_viewmodel.dart';
import 'package:omni_wire/services/app_previewer/app_preview_project_config.dart';
import 'package:omni_wire/services/app_previewer/app_preview_runner_service.dart';
import 'package:omni_wire/presentation/viewmodels/ide_shell_viewmodel.dart';
import 'package:omni_wire/services/app_project/app_project_service_imp.dart';
import 'package:omni_wire/services/project/project_service_imp.dart';

class _Projects extends ProjectServiceLinux {
  String? open;

  @override
  String? get projectDirectory => open;
}

class _Apps extends AppProjectServiceImp {
  _Apps() : super(AppPreviewProjectConfig());

  @override
  Future<Result<String>> ensureApp(String projectDirectory) async =>
      Result('$projectDirectory/app', false, '');
}

/// Stands in for Flutter: a shell script that prints a URL and waits.
void main() {
  test('switching projects serves the new app, without an error', () async {
    final root = Directory.systemTemp.createTempSync('omniwire');
    addTearDown(() => root.deleteSync(recursive: true));
    final flutter = File('${root.path}/flutter')
      ..writeAsStringSync(
        '#!/bin/sh\npwd >> ${root.path}/served\n'
        'echo http://127.0.0.1:5000\nread line\nexit 0\n',
      );
    Process.runSync('chmod', ['+x', flutter.path]);
    for (final project in ['a', 'b']) {
      for (final folder in ['web', 'lib']) {
        Directory('${root.path}/$project/app/$folder')
            .createSync(recursive: true);
      }
      File('${root.path}/$project/app/pubspec.yaml').createSync();
      File('${root.path}/$project/app/lib/main.dart').createSync();
      Directory('${root.path}/$project/app/assets').createSync();
      File('${root.path}/$project/app/assets/screen.json')
          .writeAsStringSync('{"device":"$project","rooms":[]}');
    }

    final projects = _Projects()..open = '${root.path}/a';
    final runner = AppPreviewRunnerService();
    final events = <AppPreviewRunnerEvent>[];
    runner.events.listen(events.add);
    final viewModel = AppBuilderViewModel(
      runner: runner,
      projectConfig: AppPreviewProjectConfig(flutterExecutable: flutter.path),
      projectService: projects,
      appProjects: _Apps(),
      shell: IdeShellViewmodel(projects),
    );
    addTearDown(runner.stop);

    final first = viewModel.start();
    projects.open = '${root.path}/b'; // switched while the first is starting
    await viewModel.start();
    await first;
    await Future<void>.delayed(const Duration(milliseconds: 200));

    expect(viewModel.previewError, isNull);
    expect(viewModel.previewUrl, 'http://127.0.0.1:5000');
    expect(events, isEmpty);
    expect(
      File('${root.path}/served').readAsLinesSync().last,
      '${root.path}/b/app',
    );
  });

  test(
    'a server left by a killed OmniWire is stopped, others are not',
    () async {
      final root = Directory.systemTemp.createTempSync('omniwire');
      addTearDown(() => root.deleteSync(recursive: true));
      final other = Directory.systemTemp.createTempSync('omniwire');
      addTearDown(() => other.deleteSync(recursive: true));
      final pidFile = File('${root.path}/.dart_tool/omniwire_preview.pid')
        ..parent.createSync();
      Future<Process> server(String directory) => Process.start('sh', [
        '-c',
        'read line',
        'web-server',
      ], workingDirectory: directory);
      final runner = AppPreviewRunnerService();

      final unrelated = await server(other.path);
      addTearDown(unrelated.kill);
      pidFile.writeAsStringSync('${unrelated.pid}');
      await runner.stopLeftover(root.path);
      expect(Directory('/proc/${unrelated.pid}').existsSync(), isTrue);

      final left = await server(root.path);
      pidFile.writeAsStringSync('${left.pid}');
      await runner.stopLeftover(root.path);
      expect(await left.exitCode, isNot(0));
      expect(pidFile.existsSync(), isFalse);
    },
  );

  test('a design made during the start reloads the preview', () async {
    final root = Directory.systemTemp.createTempSync('omniwire');
    addTearDown(() => root.deleteSync(recursive: true));
    final app = Directory('${root.path}/app');
    for (final folder in ['web', 'lib', 'assets']) {
      Directory('${app.path}/$folder').createSync(recursive: true);
    }
    File('${app.path}/pubspec.yaml').createSync();
    File('${app.path}/lib/main.dart').createSync();
    final screen = File('${app.path}/assets/screen.json')
      ..writeAsStringSync('{"device":"a","rooms":[]}');
    // Edits the screen before it is ready, then records what it is told.
    final flutter = File('${root.path}/flutter')
      ..writeAsStringSync(
        '#!/bin/sh\necho edited > ${screen.path}\n'
        'echo http://127.0.0.1:5000\n'
        'while read line; do echo \$line >> ${root.path}/keys; '
        '[ \$line = q ] && exit 0; done\n',
      );
    Process.runSync('chmod', ['+x', flutter.path]);
    final projects = _Projects()..open = root.path;
    final viewModel = AppBuilderViewModel(
      runner: AppPreviewRunnerService(),
      projectConfig: AppPreviewProjectConfig(flutterExecutable: flutter.path),
      projectService: projects,
      appProjects: _Apps(),
      shell: IdeShellViewmodel(projects),
    );

    await viewModel.start();
    await viewModel.runner.stop();
    expect(File('${root.path}/keys').readAsLinesSync(), ['r', 'q']);
  });
}
