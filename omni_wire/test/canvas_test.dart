import 'package:omni_wire/services/app_previewer/app_preview_project_config.dart';
import 'package:omni_wire/services/app_project/app_project_service_imp.dart';

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:omni_wire/domain/entities/condition_group.dart';
import 'package:omni_wire/presentation/viewmodels/embedded_code_builder_viewmodel.dart';
import 'package:omni_wire/presentation/viewmodels/ide_shell_viewmodel.dart';
import 'package:omni_wire/presentation/viewmodels/notifications_viewmodel.dart';
import 'package:omni_wire/presentation/widgets/component_panel.dart';
import 'package:omni_wire/presentation/widgets/workflow_canvas.dart';
import 'package:omni_wire/services/code_generator/code_generator_service_imp.dart';
import 'package:omni_wire/services/components/components_service_imp.dart';
import 'package:omni_wire/services/firmware/firmware_service_imp.dart';
import 'package:omni_wire/services/project/project_service_imp.dart';
import 'package:state_shell/material.dart';

import 'boards.dart';

class _Picker implements ProjectPathPicker {
  _Picker(this.directory);
  final String directory;
  String? file;

  @override
  Future<String?> pickProjectDirectory() async => directory;

  @override
  Future<String?> pickProjectFile() async => file;
}

void main() {
  late Directory temporary;
  late _Picker picker;
  late IdeShellViewmodel shell;
  late EmbeddedCodeBuilderViewmodel vm;
  final generator = CodeGeneratorServiceImp();

  setUp(() async {
    temporary = Directory.systemTemp.createTempSync('omni-canvas-');
    picker = _Picker(temporary.path);
    shell = IdeShellViewmodel(ProjectServiceLinux(pathPicker: picker));
    vm = EmbeddedCodeBuilderViewmodel(
      ComponentsServiceImp()..componentPath = '../components',
      shell,
      NotificationsViewmodel(),
      AppProjectServiceImp(AppPreviewProjectConfig()),
    );
    await shell.createProject('p', esp32);
  });

  tearDown(() => temporary.deleteSync(recursive: true));

  /// Press the BOOT button, toggle the onboard LED.
  void buildToggle() {
    final button = vm.library.firstWhere(
      (c) => c.componentName.startsWith('button'),
    );
    final led = vm.library.firstWhere((c) => c.componentName.startsWith('led'));
    vm.addComponent(button);
    vm.addComponent(led);
    final [b, l] = vm.project!.components;
    vm.setValue(b.setup.selections.single, '0');
    vm.setValue(l.setup.selections.single, '2');
    vm.addWorkflow();
    final workflow = vm.project!.workflows.single;
    vm.addCondition(workflow.conditions, b.triggers.first);
    vm.addAction(workflow, l.actions[2]);
  }

  test('what is built on the canvas is saved and generates a sketch', () async {
    buildToggle();
    final led = vm.project!.components.last;
    vm.removeComponent(led);
    expect(vm.notices.notices.single.message, contains('used in a workflow'));
    expect(vm.project!.components, hasLength(2));
    vm.addComponent(
      vm.library.firstWhere((c) => c.componentName.startsWith('led')),
    );
    expect(vm.project!.components.last.componentName, 'led_3');
    vm.removeComponent(vm.project!.components.last);
    vm.addGroup(vm.project!.workflows.single.conditions);
    vm.removeCondition(
      vm.project!.workflows.single.conditions,
      vm.project!.workflows.single.conditions.conditions
          .whereType<ConditionGroup>()
          .single,
    );

    final before = generator.generate(vm.project!);
    expect(before.errorMessage, '');
    picker.file = '${temporary.path}/p/state';
    await shell.loadProject();
    expect(generator.generate(vm.project!).data, before.data);
  });

  test('the build writes the sketch and passes the port on', () async {
    buildToggle();
    // "echo" stands in for arduino-cli and prints its arguments.
    final firmware = FirmwareServiceImp(generator, executable: 'echo');
    final log = <String>[];
    final result = await firmware.build(
      vm.project!,
      shell.projectService.projectDirectory!,
      port: '/dev/ttyUSB0',
      onLog: log.add,
    );
    expect(result.errorMessage, '');
    expect(File('${temporary.path}/p/sketch/sketch.ino').existsSync(), isTrue);
    expect(
      log.last,
      'compile --fqbn esp32:esp32:esp32 --upload --port /dev/ttyUSB0 '
      '${temporary.path}/p/sketch',
    );
  });

  testWidgets('a workflow can be shown and edited', (tester) async {
    tester.view.physicalSize = const Size(1600, 1000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    buildToggle();
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: ListenableBuilder(
            listenable: vm,
            builder: (context, _) => Row(
              children: [
                Expanded(child: workflowCanvas(vm)),
                SizedBox(width: 320, child: componentPanel(vm)),
              ],
            ),
          ),
        ),
      ),
    );
    expect(find.text('button_1 was pressed (once)'), findsOneWidget);
    expect(find.text('Toggle led_2'), findsOneWidget);

    await tester.tap(find.text('AND'));
    await tester.pump();
    expect(find.text('OR'), findsOneWidget);

    await tester.tap(find.text('Add Action'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Set led_2 brightness'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextFormField), '40');
    await tester.pump();
    expect(generator.generate(vm.project!).data, contains('led_2_level = 40;'));
    expect(tester.takeException(), isNull);
  });
}
