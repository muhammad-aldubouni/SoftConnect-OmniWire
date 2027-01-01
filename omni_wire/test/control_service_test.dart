import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:omni_wire/domain/entities/control_definition.dart';
import 'package:omni_wire/services/app_previewer/app_preview_project_config.dart';
import 'package:omni_wire/services/app_previewer/app_preview_runner_service.dart';
import 'package:omni_wire/services/app_project/app_project_service_imp.dart';
import 'package:omni_wire/services/code_generator/code_generator_service_imp.dart';
import 'package:omni_wire/services/controls/control_service_imp.dart';
import 'package:omni_wire/services/firmware/firmware_service_imp.dart';
import 'package:omni_wire/services/toolchain/toolchain.dart';

void main() {
  test(
    'a new control is checked, published and copied into a project',
    () async {
      final work = Directory.systemTemp.createTempSync('omni-maker-');
      addTearDown(() => work.deleteSync(recursive: true));
      // Not the repository's template: publishing writes into it.
      final template = '${work.path}/app_template';
      Directory(template).createSync();
      for (final name in [
        'lib',
        'assets',
        'test',
        'pubspec.yaml',
        'pubspec.lock',
        'analysis_options.yaml',
      ]) {
        Process.runSync('cp', ['-a', '../app_template/$name', template]);
      }
      final config = AppPreviewProjectConfig(projectDirectory: template);
      final apps = AppProjectServiceImp(config);
      final generator = CodeGeneratorServiceImp();
      final service = ControlServiceImp(
        config,
        apps,
        generator,
        FirmwareServiceImp(generator),
      );

      final workshop = (await service.prepare()).data!;
      expect(service.create('Gauge 2', 'slider').error, isTrue); // a digit
      expect(service.create('Slider', 'slider').error, isTrue); // taken
      // Two words, so the underscore goes all the way to the sketch.
      expect(service.create('Color Wheel', 'switch').data, 'color_wheel');
      ControlStatus status() => service
          .list()
          .data!
          .firstWhere((c) => c.name == 'color_wheel')
          .status;
      expect(status(), ControlStatus.draft);

      Future<List<String>> problems() async {
        final checked = await service.publish('color_wheel');
        expect(checked.errorMessage, '');
        return checked.data!;
      }

      bool published() =>
          Directory('$template/lib/controls/color_wheel').existsSync();

      final control = service.load('color_wheel').data!;
      expect(control.settings.map((s) => s.key), [
        'label',
        'icon',
        'on',
        'off',
      ]);

      control.triggers.first.condition = 'app_<id>_value == @<id>.gone@';
      expect(service.save(control).error, isFalse);
      expect((await problems()).single, contains('not a setting'));

      control.triggers.first.condition = 'app_<id>_value == nonsense';
      service.save(control);
      expect((await problems()).first, contains('do not compile'));
      control.triggers.first.condition = 'app_<id>_value == @<id>.on@';
      control.settings.add(
        ControlSetting(
          label: 'Speed',
          key: 'speed',
          kind: SettingKind.number,
          value: '5',
        ),
      );
      service.save(control);

      final code = File(service.codeFile('color_wheel'));
      final good = code.readAsStringSync();
      code.writeAsStringSync('$good\nbroken');
      expect(await problems(), isNotEmpty);
      expect(published(), isFalse);

      code.writeAsStringSync(good);
      expect(await problems(), isEmpty);
      expect(published(), isTrue);
      expect(status(), ControlStatus.published);

      // The preview of it runs.
      expect(service.preview('color_wheel').error, isFalse);
      final runner = AppPreviewRunnerService();
      final url = await runner.start(
        config.forDirectory(workshop, target: ControlServiceImp.previewTarget),
      );
      final client = HttpClient();
      final page = await (await client.getUrl(url)).close();
      expect(page.statusCode, 200);
      client.close(force: true);
      await runner.stop();

      // A project gets it with Update Controls.
      Directory('${work.path}/project').createSync();
      // Made before the control existed.
      final old = '$template/lib/controls/color_wheel';
      Process.runSync('mv', [old, '${work.path}/aside']);
      File('$template/lib/controls/registry.dart').writeAsStringSync(
        File('../app_template/lib/controls/registry.dart').readAsStringSync(),
      );
      final app = (await apps.ensureApp('${work.path}/project')).data!;
      Process.runSync('mv', ['${work.path}/aside', old]);
      expect(apps.updateControls(app).data, ['color_wheel']);
      expect(
        apps.controlTriggers(app).data!['color_wheel'],
        hasLength(control.triggers.length),
      );
      final tools = Toolchain.instance;
      for (final folder in [app, template]) {
        for (final arguments in [
          ['pub', 'get'],
          ['analyze'],
        ]) {
          final run = await Process.run(
            tools.flutter,
            arguments,
            workingDirectory: folder,
            environment: tools.environment,
          );
          expect(run.exitCode, 0, reason: '${run.stdout}');
        }
      }
    },
    timeout: const Timeout(Duration(minutes: 10)),
  );
}
