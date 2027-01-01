import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:omni_wire/core/services_registeration.dart';
import 'package:omni_wire/domain/entities/control_definition.dart';
import 'package:omni_wire/domain/entities/result.dart';
import 'package:omni_wire/presentation/viewmodels/controls_viewmodel.dart';
import 'package:omni_wire/presentation/views/controls.dart';
import 'package:omni_wire/services/app_previewer/app_preview_project_config.dart';
import 'package:omni_wire/services/app_previewer/app_preview_runner_service.dart';
import 'package:omni_wire/services/controls/control_service.dart';
import 'package:state_shell/material.dart';
import 'package:webview_all_linux/webview_all_linux.dart';

class _Service implements ControlService {
  int saved = 0;
  final made = <String>[];

  @override
  Future<Result<String>> prepare() async => const Result('/w', false, '');
  @override
  Result<List<ControlInfo>> list() => Result(
    [
      const ControlInfo('switch', ControlStatus.builtIn),
      for (final name in made) ControlInfo(name, ControlStatus.draft),
    ],
    false,
    '',
  );
  @override
  Result<String> create(String title, String base) {
    made.add('dimmer');
    return const Result('dimmer', false, '');
  }

  @override
  Result<ControlDefinition> load(String name) => Result(
    ControlDefinition(
      name,
      [
        ControlSetting(label: 'Label', key: 'label', kind: SettingKind.text),
        ControlSetting(label: 'Level', key: 'level', kind: SettingKind.number),
        ControlSetting(label: 'Mode', key: 'mode', kind: SettingKind.list),
      ],
      [ControlTrigger(name: 'changes', condition: 'app_<id>_changed')],
    ),
    false,
    '',
  );
  @override
  Result<bool> save(ControlDefinition control) {
    saved++;
    return const Result(true, false, '');
  }

  @override
  Result<bool> preview(String name) => const Result(true, false, '');
  @override
  Future<Result<List<String>>> check(String name) async =>
      const Result(['Something is wrong.'], false, '');
  @override
  Future<Result<List<String>>> publish(String name) async =>
      const Result([], false, '');
  @override
  String codeFile(String name) => '/w/$name';
}

/// Never gets as far as a page: a test has no Flutter server. Stopping it
/// ends the start with an error, as the real one does.
class _Runner extends AppPreviewRunnerService {
  int started = 0;
  Completer<Uri>? _starting;

  @override
  Future<void> stopLeftover(String directory) async {}

  @override
  Future<Uri> start(AppPreviewProjectConfig config) {
    started++;
    return (_starting = Completer<Uri>()).future;
  }

  @override
  Future<void> stop() async {
    final starting = _starting;
    _starting = null;
    starting?.completeError(StateError('stopped'));
  }
}

class _Config extends AppPreviewProjectConfig {
  @override
  Future<int?> portFor(String directory) async => null;
}

void main() {
  test('typed changes are saved, not thrown away', () async {
    final service = _Service();
    final vm = ControlsViewmodel(service, _Runner(), _Config());
    await vm.open();
    vm.create('Dimmer', 'switch');
    vm.edited();
    vm.select(vm.controls.first); // another control
    expect(service.saved, 1);
    vm.select(vm.controls.last);
    vm.edited();
    await vm.leave(); // another tab
    expect(service.saved, 2);
  });

  test('coming back during a check still starts the preview', () async {
    final runner = _Runner();
    final vm = ControlsViewmodel(_Service(), runner, _Config());
    await vm.open();
    await pumpEventQueue();
    expect(runner.started, 1);
    final checking = vm.check();
    await vm.leave();
    await vm.open();
    await checking;
    await pumpEventQueue();
    expect(vm.busy, isFalse);
    expect(runner.started, 2);
  });

  testWidgets('a control is made, edited and checked', (tester) async {
    LinuxWebViewPlatform.registerWith();
    final service = _Service();
    serviceContainer.registerSingleton(
      ControlsViewmodel(service, _Runner(), _Config()),
    );
    tester.view.physicalSize = const Size(1280, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      const MaterialApp(home: Scaffold(body: Controls())),
    );
    await tester.pump();

    Future<void> tap(Finder finder) async {
      await tester.ensureVisible(finder);
      await tester.pump(const Duration(milliseconds: 300));
      await tester.tap(finder);
      await tester.pump(const Duration(milliseconds: 300));
      expect(tester.takeException(), isNull);
    }

    // A built-in can be looked at, not changed.
    await tap(find.text('switch').first);
    expect(find.textContaining('Built-in: to change it'), findsOneWidget);
    expect(find.text('Publish'), findsNothing);

    await tester.enterText(find.byType(TextField).first, 'Dimmer');
    await tap(find.text('Create'));
    // An untouched form is not written over the file.
    await tap(find.text('Check'));
    expect(find.textContaining('Something is wrong.'), findsOneWidget);
    expect(service.saved, 0);

    await tap(find.widgetWithText(TextButton, 'Number'));
    await tap(find.widgetWithText(TextButton, 'Above'));
    await tap(find.text('Save'));
    expect(service.saved, 1);
    expect(find.textContaining('Saved.'), findsOneWidget);
    await tap(find.text('Publish'));
    expect(find.textContaining('Published.'), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
    expect(tester.takeException(), isNull);
  });
}
