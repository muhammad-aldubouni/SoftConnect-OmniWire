import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:omni_wire/core/enums/board.dart';
import 'package:omni_wire/presentation/viewmodels/designer_viewmodel.dart';
import 'package:omni_wire/presentation/viewmodels/ide_shell_viewmodel.dart';
import 'package:omni_wire/presentation/widgets/designer_panel.dart';
import 'package:omni_wire/services/app_previewer/app_preview_project_config.dart';
import 'package:omni_wire/services/app_project/app_project_service_imp.dart';
import 'package:omni_wire/services/project/project_service_imp.dart';
import 'package:state_shell/material.dart';

class _Picker implements ProjectPathPicker {
  _Picker(this.root);

  final String root;

  @override
  Future<String?> pickProjectDirectory() async => root;

  @override
  Future<String?> pickProjectFile() async => '$root/home/state';
}

void main() {
  testWidgets('rooms and controls reach the app and are saved', (tester) async {
    tester.view.physicalSize = const Size(700, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final root = Directory.systemTemp.createTempSync('omniwire');
    addTearDown(() => root.deleteSync(recursive: true));

    final projects = ProjectServiceLinux(pathPicker: _Picker(root.path));
    final shell = IdeShellViewmodel(projects);
    final apps = AppProjectServiceImp(AppPreviewProjectConfig());
    final vm = DesignerViewmodel(shell, projects, apps);
    await shell.createProject('home', Board.esp32);

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: ListenableBuilder(
            listenable: vm,
            builder: (context, _) => Row(
              children: [
                for (final panel in [roomsPanel, propertiesPanel])
                  Expanded(child: panel(context, vm)),
              ],
            ),
          ),
        ),
      ),
    );
    Future<void> tap(Finder finder) async {
      await tester.ensureVisible(finder);
      await tester.tap(finder);
      await tester.pumpAndSettle();
    }

    await tap(find.text('Add Room'));
    expect(find.text('Controls appear once the app is ready.'), findsOneWidget);

    // The app as the first preview would leave it, with the real types.
    final app = '${root.path}/home/home';
    Directory('$app/assets').createSync(recursive: true);
    File('$app/pubspec.yaml').createSync();
    File(
      '../app_template/assets/control_types.json',
    ).copySync('$app/assets/control_types.json');
    File(
      '$app/assets/screen.json',
    ).writeAsStringSync('{"device":"kept","rooms":[]}');

    await tester.enterText(find.widgetWithText(TextFormField, 'Room'), 'Hall');
    await tester.pumpAndSettle();
    for (final type in ['switch', 'slider']) {
      await tap(find.text('Add Control'));
      await tap(find.text(type));
    }
    Finder field(String label) => find.widgetWithText(TextFormField, label);
    await tester.enterText(field('Label'), 'Fan');
    await tester.enterText(field('Maximum (-100000 to 100000)'), '0');
    await tester.pumpAndSettle();
    expect(find.text('Maximum must be above minimum.'), findsOneWidget);
    await tester.enterText(field('Maximum (-100000 to 100000)'), '255');
    await tester.pumpAndSettle();

    Map<String, dynamic> screen() =>
        jsonDecode(File('$app/assets/screen.json').readAsStringSync())
            as Map<String, dynamic>;
    expect(screen()['device'], 'kept');
    final room = (screen()['rooms'] as List).single as Map<String, dynamic>;
    expect(room['name'], 'Hall');
    final [lamp, fan] = room['controls'] as List;
    expect(lamp['id'], 'switch_1');
    expect(lamp['on'], '1');
    expect((fan['id'], fan['type']), ('slider_2', 'slider'));
    expect((fan['label'], fan['max']), ('Fan', '255'));

    // Selecting the other control shows its own values.
    await tap(find.text('Switch'));
    expect(find.text('Value when on'), findsOneWidget);
    expect(find.text('Fan'), findsOneWidget); // only the list entry

    await tap(find.byTooltip('Remove room'));
    expect(find.text('Remove the controls in Hall first.'), findsOneWidget);

    final reopened = (await projects.loadProject()).data!;
    expect(reopened.sections.single.name, 'Hall');
    expect(reopened.sections.single.controls.map((c) => c.name), [
      'switch_1',
      'slider_2',
    ]);
    expect(tester.takeException(), isNull);
  });
}
