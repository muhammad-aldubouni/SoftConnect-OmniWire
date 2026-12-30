import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:omni_wire/core/enums/board.dart';
import 'package:omni_wire/domain/entities/project.dart';
import 'package:omni_wire/domain/entities/room.dart';
import 'package:omni_wire/domain/models/project_model.dart';
import 'package:omni_wire/presentation/viewmodels/designer_viewmodel.dart';
import 'package:omni_wire/presentation/viewmodels/ide_shell_viewmodel.dart';
import 'package:omni_wire/services/app_previewer/app_preview_project_config.dart';
import 'package:omni_wire/services/app_project/app_project_service_imp.dart';
import 'package:omni_wire/services/project/project_service_imp.dart';

class _Projects extends ProjectServiceLinux {
  _Projects(this.folder);
  final String folder;

  @override
  String? get projectDirectory => folder;
}

class _Apps extends AppProjectServiceImp {
  _Apps(this.app) : super(AppPreviewProjectConfig());
  final String app;

  @override
  String? findApp(String projectDirectory) => app;
}

void main() {
  test('app settings and order reach the app and survive a save', () {
    final app = Directory.systemTemp.createTempSync('omni-design-');
    addTearDown(() => app.deleteSync(recursive: true));
    Directory('${app.path}/assets').createSync();
    File('../app_template/assets/control_types.json')
        .copySync('${app.path}/assets/control_types.json');
    final screen = File('${app.path}/assets/screen.json')
      ..writeAsStringSync('{"device": "demo", "rooms": []}');

    // A project saved before there were app settings.
    final old = ProjectModel.fromJson({
      'name': 'p',
      'path': app.path,
      'components': <dynamic>[],
    }).toEntity();
    expect(old.appearance, isNull);

    final project = Project(
      name: 'p',
      path: app.path,
      board: Board.esp32,
      components: [],
      workflows: [],
      controls: [],
      sections: [Room('Hall')],
    );
    final shell = IdeShellViewmodel(_Projects(app.path))
      ..currentProject = project;
    final vm = DesignerViewmodel(shell, _Projects(app.path), _Apps(app.path));

    expect(vm.types.map((t) => t.name), isNot(contains('app')));
    final title = vm.appearance!.selections.firstWhere(
      (s) => s.replace == 'title',
    );
    vm.setValue(title, 'My Home');

    final room = project.sections.single;
    vm.addControl(room, vm.types.firstWhere((t) => t.name == 'switch'));
    vm.addControl(room, vm.types.firstWhere((t) => t.name == 'choice'));
    // As saved before the icon list grew: refreshed, value kept.
    final icon = room.controls.first.selections.firstWhere(
      (s) => s.replace == 'icon',
    )..value = 'lock';
    room.controls.first.selections.remove(icon);
    vm.types;
    expect(
      room.controls.first.selections
          .firstWhere((s) => s.replace == 'icon')
          .value,
      'light',
    );
    vm.moveControl(room, room.controls.last, -1);

    final written = jsonDecode(screen.readAsStringSync()) as Map;
    expect((written['app'] as Map)['title'], 'My Home');
    expect(
      [for (final c in (written['rooms'] as List).first['controls']) c['id']],
      ['choice_2', 'switch_1'],
    );
    final again = ProjectModel.fromJson(
      jsonDecode(jsonEncode(ProjectModel.fromEntity(project).toJson()))
          as Map<String, dynamic>,
    ).toEntity();
    expect(again.appearance!.selections.first.value, 'My Home');
  });
}
