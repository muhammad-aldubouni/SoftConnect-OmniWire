import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:omni_wire/services/app_previewer/app_preview_project_config.dart';
import 'package:omni_wire/services/app_previewer/app_preview_runner_service.dart';

void main() {
  test('defaults to the adjacent stav_app Flutter project', () {
    final config = AppPreviewProjectConfig();

    expect(config.projectDirectory, '../stav_app');
    expect(config.target, 'lib/main.dart');
    expect(config.webHost, '127.0.0.1');
    expect(config.webPort, isNull);
  });

  test('reports a configured project that is missing', () async {
    final runner = AppPreviewRunnerService();
    addTearDown(runner.stop);

    await expectLater(
      runner.start(
        AppPreviewProjectConfig(projectDirectory: 'test/missing_preview_app'),
      ),
      throwsA(isA<FileSystemException>()),
    );
  });

  test(
    'starts Flutter Web, accepts reload commands, and reloads on Dart changes',
    () async {
      final temporaryDirectory = await Directory.systemTemp.createTemp(
        'omni_wire_preview_runner_',
      );
      addTearDown(() => temporaryDirectory.delete(recursive: true));

      final projectDirectory = Directory('${temporaryDirectory.path}/project');
      await Directory('${projectDirectory.path}/web').create(recursive: true);
      await Directory('${projectDirectory.path}/lib').create(recursive: true);
      await File(
        '${projectDirectory.path}/pubspec.yaml',
      ).writeAsString('name: preview_test\nenvironment:\n  sdk: ^3.0.0\n');
      final sourceFile = File('${projectDirectory.path}/lib/main.dart');
      await sourceFile.writeAsString('void main() {}');

      final fakeFlutter = File('${temporaryDirectory.path}/fake_flutter');
      await fakeFlutter.writeAsString(r'''
#!/bin/sh
for argument in "$@"; do
  echo "arg:$argument"
done
echo "App served at http://localhost:7357"
while IFS= read -r command; do
  if [ "$command" = "q" ]; then
    exit 0
  fi
  echo "received:$command"
done
''');
      await Process.run('chmod', ['+x', fakeFlutter.path]);

      final runner = AppPreviewRunnerService();
      addTearDown(runner.stop);
      final url = await runner.start(
        AppPreviewProjectConfig(
          projectDirectory: projectDirectory.path,
          flutterExecutable: fakeFlutter.path,
          startupTimeout: const Duration(seconds: 5),
          reloadDebounce: const Duration(milliseconds: 20),
        ),
      );

      expect(url, Uri.parse('http://localhost:7357'));
      expect(runner.recentOutput, isNot(contains('arg:--web-port')));

      await runner.hotReload();
      await Future<void>.delayed(const Duration(milliseconds: 50));
      expect(runner.recentOutput, contains('received:r'));

      await sourceFile.writeAsString('void main() { print("updated"); }');
      await Future<void>.delayed(const Duration(milliseconds: 300));
      expect(runner.recentOutput, contains('received:r'));

      await runner.hotRestart();
      await Future<void>.delayed(const Duration(milliseconds: 50));
      expect(runner.recentOutput, contains('received:R'));
    },
    skip: !Platform.isLinux,
  );
}
