import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:omni_wire/core/services_registeration.dart';
import 'package:omni_wire/presentation/views/library.dart';
import 'package:omni_wire/services/boards/boards_service_imp.dart';
import 'package:omni_wire/services/components/component_service.dart';
import 'package:omni_wire/services/components/components_service_imp.dart';
import 'package:omni_wire/services/wifi/wifi_service_imp.dart';
import 'package:state_shell/material.dart';

Directory copy(String from) {
  final folder = Directory.systemTemp.createTempSync('omni-lib-');
  for (final file in Directory(from).listSync().whereType<File>()) {
    file.copySync('${folder.path}/${file.uri.pathSegments.last}');
  }
  return folder;
}

void main() {
  testWidgets('boards and components are made in the Library', (tester) async {
    tester.view.physicalSize = const Size(1280, 720);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final boards = copy('../boards');
    final parts = copy('../components');
    BoardsServiceImp.instance.folder = boards.path;
    final wifi = copy('../connections');
    WifiServiceImp.instance.folder = wifi.path;
    addTearDown(() {
      WifiServiceImp.instance.folder = '../connections';
      wifi.deleteSync(recursive: true);
    });
    addTearDown(() {
      BoardsServiceImp.instance.folder = '../boards';
      boards.deleteSync(recursive: true);
      parts.deleteSync(recursive: true);
    });
    registerServices();
    serviceContainer.allowReassignment = true;
    serviceContainer.registerSingleton<ComponentsService>(
      ComponentsServiceImp()..componentPath = parts.path,
    );
    await tester.pumpWidget(const MaterialApp(home: Scaffold(body: Library())));
    await tester.pumpAndSettle();

    Finder field(String label) =>
        find.ancestor(of: find.text(label), matching: find.byType(TextField));
    Future<void> press(String text) async {
      await tester.tap(find.text(text).last);
      await tester.pumpAndSettle();
    }

    expect(find.textContaining('Built-in'), findsOneWidget);
    await tester.enterText(field('New board'), 'esp32s3');
    await press('Create');
    await tester.enterText(field('Name in lists'), 'ESP32-S3');
    await tester.pump();
    await press('Save');
    expect(find.text('Saved.'), findsOneWidget);
    expect(BoardsServiceImp.instance.byName('esp32s3').label, 'ESP32-S3');

    // The section button: a board's form has a field of the same name.
    await tester.tap(find.text('Wi-Fi').first);
    await tester.pumpAndSettle();
    expect(find.textContaining('Built-in'), findsOneWidget);
    await tester.enterText(field('New Wi-Fi family'), 'mine');
    await press('Create');
    await tester.enterText(field('Name in lists'), 'Mine');
    await tester.pump();
    await press('Save');
    expect(find.text('Saved.'), findsOneWidget);

    await press('Components');
    await tester.enterText(field('New component'), 'relay');
    await press('Create');
    // The new board is offered to it.
    await press('ESP32-S3');
    await press('Save');
    expect(find.text('Saved.'), findsOneWidget);
    expect(
      File('${parts.path}/relay.json').readAsStringSync(),
      contains('esp32s3'),
    );

    await press('Project updates');
    expect(find.text('No project open'), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
  });
}
