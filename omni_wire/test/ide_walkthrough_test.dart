import 'package:omni_wire/services/appearance/appearance_service.dart';
import 'package:omni_wire/services/appearance/appearance_service_imp.dart';
import 'package:omni_wire/presentation/viewmodels/toolchain_viewmodel.dart';
import 'package:omni_wire/domain/entities/tool.dart';
import 'package:omni_wire/services/toolchain/toolchain_service.dart';
import 'package:omni_wire/domain/entities/connection_settings.dart';
import 'package:omni_wire/presentation/viewmodels/appearance_viewmodel.dart';
import 'package:omni_wire/presentation/views/about.dart';
import 'package:omni_wire/services/provision/provision_service.dart';

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:omni_wire/core/services_registeration.dart';
import 'package:omni_wire/domain/entities/project.dart';
import 'package:omni_wire/domain/entities/result.dart';
import 'package:omni_wire/domain/entities/room.dart';
import 'package:omni_wire/presentation/views/ide_shell.dart';
import 'package:omni_wire/presentation/widgets/app_preview_canvas.dart';
import 'package:omni_wire/presentation/viewmodels/ide_shell_viewmodel.dart';
import 'package:omni_wire/services/components/component_service.dart';
import 'package:omni_wire/domain/entities/board.dart';
import 'package:omni_wire/services/components/components_service_imp.dart';
import 'package:omni_wire/services/firmware/firmware_service.dart';
import 'package:omni_wire/services/project/project_servcie.dart';
import 'package:omni_wire/services/project/project_service_imp.dart';
import 'package:omni_wire/services/app_previewer/app_preview_project_config.dart';
import 'package:omni_wire/services/app_previewer/app_preview_runner_service.dart';
import 'package:omni_wire/services/app_project/app_project_service.dart';
import 'package:omni_wire/services/app_project/app_project_service_imp.dart';
import 'package:omni_wire/domain/entities/code_block.dart';
import 'package:omni_wire/domain/entities/selection.dart';
import 'package:state_shell/material.dart';
import 'package:webview_all_linux/webview_all_linux.dart';

import 'boards.dart';

class _Picker implements ProjectPathPicker {
  _Picker(this.directory);
  final String directory;

  @override
  Future<String?> pickProjectDirectory() async => directory;

  @override
  Future<String?> pickProjectFile() async => null;
}

class _Firmware implements FirmwareService {
  @override
  Future<Result<List<String>>> ports() async =>
      const Result(['/dev/ttyUSB0'], false, '');

  @override
  Future<Result<bool>> build(
    Project project,
    String projectDirectory, {
    String? port,
    String? connectionHeader,
    required void Function(String line) onLog,
  }) async {
    onLog('uploaded to $port');
    return const Result(true, false, '');
  }
}

/// Never runs Flutter; the preview just reports that it could not start.
class _Runner extends AppPreviewRunnerService {
  @override
  Future<Uri> start(AppPreviewProjectConfig config) async =>
      throw StateError('no preview in tests');
}

class _AppProjects extends AppProjectServiceImp {
  _AppProjects() : super(AppPreviewProjectConfig());

  /// A copy of the template stands in for the project's app: same controls,
  /// and what the IDE writes into it stays out of the repository.
  late final String _app = () {
    final folder = Directory.systemTemp.createTempSync('omni-walk-app-');
    addTearDown(() => folder.deleteSync(recursive: true));
    for (final name in ['lib', 'assets', 'pubspec.yaml']) {
      Process.runSync('cp', ['-a', '../app_template/$name', folder.path]);
    }
    return folder.path;
  }();

  @override
  String? findApp(String projectDirectory) => _app;

  @override
  Result<bool> writeScreen(
    String appDirectory,
    List<Room> rooms, [
    CodeBlock? appearance,
  ]) => const Result(true, false, '');

  @override
  Future<Result<String>> ensureApp(String projectDirectory) async =>
      Result(projectDirectory, false, '');
}

/// The real port check needs real sockets, which widget tests do not run.
class _Config extends AppPreviewProjectConfig {
  @override
  Future<int?> portFor(String directory) async => null;
}

/// Never builds or starts a broker.
class _Provision implements ProvisionService {
  @override
  set onExit(void Function(String output) listener) {}

  @override
  Future<Result<ConnectionSettings>> ensureReady(String project) async =>
      const Result(null, false, '');

  @override
  void pause(String project) {}

  @override
  void resume(String project) {}
}

/// Everything installed, whatever this machine has.
class _Tools implements ToolchainService {
  @override
  String get folder => '/tools';
  @override
  bool get complete => true;
  @override
  bool get androidReady => false;
  @override
  Future<Result<bool>> installAndroid({
    required void Function(String line) onLog,
  }) async => const Result(true, false, '');
  @override
  Map<Tool, String?> installed() => {for (final tool in Tool.values) tool: '1'};
  @override
  Result<bool> setFolder(String? folder) => const Result(true, false, '');
  @override
  Future<Result<bool>> installCore(
    Board board, {
    required void Function(String line) onLog,
  }) async => const Result(true, false, '');
  @override
  Future<Result<bool>> update({
    required void Function(String line) onLog,
  }) async => const Result(true, false, '');
}

/// The user's first trial, by tapping, at the app's default window size.
void main() {
  testWidgets('BOOT button toggles the onboard LED', (tester) async {
    tester.view.physicalSize = const Size(1280, 720);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final temporary = Directory.systemTemp.createTempSync('omni-walk-');
    addTearDown(() => temporary.deleteSync(recursive: true));

    registerServices();
    serviceContainer.allowReassignment = true;
    serviceContainer.registerSingleton<ProjectServcie>(
      ProjectServiceLinux(pathPicker: _Picker(temporary.path)),
    );
    serviceContainer.registerSingleton<ComponentsService>(
      ComponentsServiceImp()..componentPath = '../components',
    );
    serviceContainer.registerSingleton<FirmwareService>(_Firmware());
    serviceContainer.registerSingleton(
      ToolchainViewmodel(_Tools(), inUse: () => false),
    );
    // Not the user's own settings file.
    final look = Directory.systemTemp.createTempSync('omni-look-');
    addTearDown(() => look.deleteSync(recursive: true));
    serviceContainer.registerSingleton<AppearanceService>(
      AppearanceServiceImp(File('${look.path}/appearance.json')),
    );
    serviceContainer.registerSingleton<AppPreviewRunnerService>(_Runner());
    serviceContainer.registerSingleton<AppProjectService>(_AppProjects());
    serviceContainer.registerSingleton<AppPreviewProjectConfig>(_Config());
    serviceContainer.registerSingleton<ProvisionService>(_Provision());
    LinuxWebViewPlatform.registerWith();

    await tester.pumpWidget(
      const MaterialApp(home: Scaffold(body: IDEShell())),
    );

    Future<void> tap(Finder finder) async {
      await tester.ensureVisible(finder);
      await tester.pumpAndSettle();
      await tester.tap(finder);
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    }

    // Opening the preview must not redraw the header during a build.
    await tap(find.text('App Builder'));
    expect(find.text('No project open'), findsOneWidget);

    // The Firmware tab first, to check that it follows a later project.
    await tap(find.text('Firmware'));
    expect(find.text('Create or open a project first.'), findsOneWidget);
    await serviceContainer.get<IdeShellViewmodel>().createProject(
      'trial',
      esp32,
    );
    await tester.pumpAndSettle();
    expect(find.text('Create or open a project first.'), findsNothing);

    await tap(find.text('App Builder'));
    expect(find.textContaining('no preview in tests'), findsOneWidget);

    // Leaving the tab and coming back keeps the preview and its zoom.
    await tap(find.byTooltip('Zoom out'));
    final preview = tester.state(find.byType(AppPreviewCanvas));
    final zoom = find.textContaining(RegExp(r'^\d+%$'));
    final shown = tester.widget<Text>(zoom).data;
    await tap(find.text('Firmware'));
    expect(find.byType(AppPreviewCanvas), findsNothing); // hidden
    await tap(find.text('App Builder'));
    expect(tester.state(find.byType(AppPreviewCanvas)), same(preview));
    expect(tester.widget<Text>(zoom).data, shown);

    await tap(find.text('Controller Behavior').first);
    for (final (name, pin) in [
      ('button', '0  (BOOT button'),
      ('led', '2  (onboard LED'),
    ]) {
      await tap(find.text('Add Component'));
      await tap(find.text(name));
      await tap(find.byType(DropdownButtonFormField<String>).last);
      await tap(
        find
            .byWidgetPredicate(
              (w) => w is Text && (w.data?.startsWith(pin) ?? false),
            )
            .last,
      );
    }
    await tap(find.text('Add Workflow'));
    await tap(find.text('Add Condition'));
    await tap(find.text('button_1 was pressed (once)').last);
    await tap(find.text('Add Group'));
    await tap(find.byTooltip('Remove group'));
    await tap(find.text('Add Action'));
    await tap(find.text('Toggle led_2').last);

    await tap(find.text('Firmware'));
    final code = find.textContaining('void loop()');
    expect(code, findsOneWidget);
    await tap(find.text('Upload'));
    expect(find.text('Uploaded.'), findsOneWidget);

    final sketch = tester.widget<EditableText>(code).controller.text;
    // Let the success messages expire.
    await tester.pump(const Duration(seconds: 5));
    await tester.pumpAndSettle();
    expect(sketch, contains('button_1_pin = 0;'));
    expect(sketch, contains('led_2_pin = 2;'));
    // A control of the app as a condition, and its value in an action.
    final project = serviceContainer.get<IdeShellViewmodel>().currentProject!;
    project.sections.add(
      Room('Hall', [
        CodeBlock(
          name: 'slider_1',
          code: [],
          selections: [
            Selection(
              name: 'Label',
              replace: 'label',
              inputType: 'text',
              range: null,
              items: const [],
              value: 'Fan',
            ),
          ],
        ),
      ]),
    );
    await tap(find.text('Controller Behavior').first);
    await tap(find.text('Add Condition').last);
    await tap(find.text('Fan changes').last);
    await tap(find.text('Add Action'));
    await tap(find.text('Set led_2 brightness').last);
    await tap(find.byTooltip('Use an app control'));
    await tap(find.text('Fan').last);
    expect(find.text('value of Fan'), findsOneWidget);

    // The project's own broker, saved in its folder.
    await tap(find.text('Settings'));
    await tap(find.text('Broker'));
    expect(find.text('Stopped'), findsOneWidget);
    await tap(find.text('Save'));
    expect(
      File('${temporary.path}/trial/broker/broker.json').existsSync(),
      isTrue,
    );
    await tester.pump(const Duration(seconds: 5));
    await tester.pumpAndSettle();

    // Then where the board connects.
    await tap(find.text('Connection'));
    Future<void> type(String label, String text) async {
      final field = find.widgetWithText(TextField, label);
      await tester.ensureVisible(field);
      await tester.enterText(field, text);
      // The focused field scrolls to itself; let that happen before tapping.
      await tester.pumpAndSettle();
    }

    await type('Wi-Fi name', 'home');
    // Automatic by default: nothing else is asked for.
    expect(find.widgetWithText(TextField, 'Server'), findsNothing);
    await tap(find.byType(Switch));
    await type('Server', '192.168.1.10');
    await type('Board username', 'board');
    await type('Board password', 'secret');
    await tap(find.text('Save'));
    expect(find.text('Connection saved.'), findsOneWidget);
    expect(
      File('${temporary.path}/trial/connection.json').readAsStringSync(),
      contains('"host":"192.168.1.10"'),
    );
    await tester.pump(const Duration(seconds: 5));
    await tester.pumpAndSettle();

    // A server's broker is set up apart from the local one.
    await tap(find.text('Deploy'));
    expect(find.text('Export zip'), findsOneWidget);
    await tap(find.text('Export zip'));
    expect(find.textContaining("Enter the server's name"), findsOneWidget);
    await tester.pump(const Duration(seconds: 5));
    await tester.pumpAndSettle();

    await tap(find.text('Live deploy'));
    await tap(find.text('Check status'));
    expect(find.text("Enter the server's name or IP."), findsOneWidget);
    await tester.pump(const Duration(seconds: 5));
    await tester.pumpAndSettle();

    // The app, built to give to others.
    await tap(find.text('Export app'));
    expect(find.text('App ID'), findsOneWidget);
    expect(find.text('Needs a Mac with Xcode.'), findsNWidgets(2));

    // The IDE's own settings.
    await tap(find.text('Appearance'));
    await tap(find.byType(Switch).at(0));
    expect(serviceContainer.get<AppearanceViewmodel>().glassPanels, isFalse);
    await tap(find.byType(Switch).at(0));
    await tap(find.text('About'));
    expect(find.text('Version ${About.version}'), findsOneWidget);
    expect(
      File('pubspec.yaml').readAsStringSync(),
      contains('version: ${About.version}'),
    );

    final out = Platform.environment['SKETCH_DIR'];
    if (out != null) {
      Directory('$out/trial_esp32').createSync(recursive: true);
      File('$out/trial_esp32/trial_esp32.ino').writeAsStringSync(sketch);
    }
  });
}
