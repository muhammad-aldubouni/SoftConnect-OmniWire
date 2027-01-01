import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:omni_wire/domain/entities/app_controls.dart';
import 'package:omni_wire/domain/entities/code_block.dart';
import 'package:omni_wire/services/app_previewer/app_preview_project_config.dart';
import 'package:omni_wire/services/app_project/app_project_service_imp.dart';
import 'package:omni_wire/services/app_project/control_folders.dart';

void main() {
  final service = AppProjectServiceImp(AppPreviewProjectConfig());

  test('each control folder reads as a code block', () {
    final types = service.controlTypes('../app_template');
    expect(types.errorMessage, '');
    // More once controls are published from the editor.
    expect(
      types.data!.map((block) => block.name),
      containsAll([...builtInControls, 'app']),
    );
    for (final selection in types.data!.expand((block) => block.selections)) {
      expect(selection.inputType, anyOf('range', 'text'));
    }
  });

  test('the template lists the controls it has', () {
    final names = [
      for (final folder in Directory('../app_template/lib/controls').listSync())
        if (File('${folder.path}/control.dart').existsSync())
          folder.uri.pathSegments.lastWhere((part) => part.isNotEmpty),
    ]..sort();
    expect(
      File('../app_template/lib/controls/registry.dart').readAsStringSync(),
      controlRegistry(names),
    );
  });

  test(
    'an update brings new controls and the built-in ones up to date',
    () async {
      final work = Directory.systemTemp.createTempSync('omni-controls-');
      addTearDown(() => work.deleteSync(recursive: true));
      // A template of its own, so that a control can be added to it.
      void write(String path, String text) => File('${work.path}/$path')
        ..createSync(recursive: true)
        ..writeAsStringSync(text);
      String read(String path) =>
          File('${work.path}/project/home/$path').readAsStringSync();
      write('template/pubspec.yaml', 'name: app_template');
      write('template/lib/controls/switch/control.dart', 'new switch');
      write('project/home/pubspec.yaml', 'name: home');
      write('project/home/assets/control_types.json', '[]');
      write('project/home/lib/controls/registry.dart', '');
      write('project/home/lib/controls/switch/control.dart', 'old switch');
      write('template/lib/controls/kit.dart', 'shared');
      write('template/lib/controls/registry.dart', 'the template\'s list');
      final apps = AppProjectServiceImp(
        AppPreviewProjectConfig(projectDirectory: '${work.path}/template'),
      );
      final app = '${work.path}/project/home';
      const wheel = 'lib/controls/color_wheel';
      write(
        'template/$wheel/control.json',
        '{"name": "color_wheel", "code": [], "selections": [], "triggers": '
            '[{"name": "<id> changes", "code": [], "selections": []}]}',
      );
      write(
        'template/$wheel/control.dart',
        "import 'package:app_template/screen.dart';",
      );

      // Opening the project copies nothing.
      expect((await apps.ensureApp('${work.path}/project')).errorMessage, '');
      expect(Directory('$app/$wheel').existsSync(), isFalse);

      expect(apps.controlsToReplace(app).data, isEmpty);
      expect(
        apps.updateControls(app).data,
        unorderedEquals(['color_wheel', 'switch', 'shared parts']),
      );
      expect(read('$wheel/control.dart'), "import 'package:home/screen.dart';");
      expect(read('lib/controls/switch/control.dart'), 'new switch');
      expect(read('lib/controls/kit.dart'), 'shared');
      expect(read('lib/controls/registry.dart'), contains("'color_wheel':"));
      expect(apps.controlTypes(app).data!.single.name, 'color_wheel');
      expect(
        apps.controlTriggers(app).data!['color_wheel']!.single.name,
        '<id> changes',
      );

      // Changed in the project: an update says so before writing over it.
      write('project/home/$wheel/control.dart', 'my wheel');
      expect(apps.controlsToReplace(app).data, ['color_wheel']);

      write('project/home/$wheel/control.json', '{');
      expect(
        apps.controlTypes(app).errorMessage,
        contains('color_wheel/control.json'),
      );
    },
  );

  test('a kind with an underscore in its name is still found', () {
    final block = CodeBlock(
      name: 'color_wheel_2 changes',
      code: ['if (app_color_wheel_2_changed) {'],
      selections: [],
    );
    expect(controlsUsedBy(block), {'color_wheel_2'});
  });
}
