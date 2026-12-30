import 'package:omni_wire/services/project/project_servcie.dart';

import 'dart:async';
import 'dart:ui' show AppExitResponse;

import 'package:omni_wire/services/app_previewer/app_preview_runner_service.dart';

import 'package:omni_wire/presentation/views/app_builder.dart';
import 'package:omni_wire/presentation/views/connection.dart';
import 'package:omni_wire/presentation/views/broker.dart';
import 'package:omni_wire/services/broker/broker_service.dart';
import 'package:omni_wire/presentation/viewmodels/broker_viewmodel.dart';
import 'package:omni_wire/presentation/views/firmware.dart';
import 'package:omni_wire/core/services_registeration.dart';
import 'package:omni_wire/core/themeing/themes.dart';
import 'package:omni_wire/presentation/widgets/canvas_header.dart';
import 'package:omni_wire/presentation/widgets/empty_state.dart';
import 'package:omni_wire/presentation/widgets/notification_host.dart';
import 'package:omni_wire/presentation/widgets/progress_strip.dart';
import 'package:omni_wire/presentation/widgets/project_widget.dart';
import 'package:omni_wire/presentation/views/embedded_code_builder.dart';
import 'package:omni_wire/presentation/viewmodels/ide_shell_viewmodel.dart';
import 'package:state_shell/material.dart';
import 'package:state_shell/state_management.dart';

class IDEShell extends StatefulWidget {
  const IDEShell({super.key});

  @override
  State<IDEShell> createState() => _IDEShellState();
}

class _IDEShellState extends State<IDEShell> {
  late final IdeShellViewmodel vm;
  late final AppLifecycleListener _lifecycle;
  bool _appKept = false;
  String? _appProject;

  @override
  void initState() {
    vm = serviceContainer.get();
    // Made now, so it stops a broker when another project opens.
    serviceContainer.get<BrokerViewmodel>();
    // A preview server left running keeps the app's port, and with a new port
    // the app forgets its saved login.
    _lifecycle = AppLifecycleListener(
      onExitRequested: () async {
        await serviceContainer.get<AppPreviewRunnerService>().stop();
        await serviceContainer.get<BrokerService>().stop();
        return AppExitResponse.exit;
      },
    );
    super.initState();
  }

  @override
  void dispose() {
    _lifecycle.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    // Children are not const, so a theme change repaints all of them.
    Theme.of(context);
    return ColoredBox(
      color: EnterpriseColors.bg,
      child: Stack(
        children: [
          Column(
            children: [
              Padding(
                padding: const EdgeInsets.all(12),
                child: buildCanvasHeader(context, vm),
              ),
              ProgressStrip(
                firmware: serviceContainer.get(),
                preview: serviceContainer.get(),
              ),
              Expanded(
                child: Observer(notifier: vm.tabsState, builder: _body),
              ),
            ],
          ),
          Positioned(
            // Centred, so a lasting error does not cover a button.
            top: 72,
            left: 0,
            right: 0,
            child: Align(
              alignment: Alignment.topCenter,
              child: NotificationHost(vm: serviceContainer.get()),
            ),
          ),
        ],
      ),
    );
  }

  /// App Builder, once opened, stays alive behind the other tabs: its preview
  /// keeps the page, scroll position and zoom. Another project drops it.
  Widget _body() {
    final showApp = vm.tabsState.data[1];
    final project = serviceContainer.get<ProjectServcie>().projectDirectory;
    if (showApp) {
      _appKept = true;
      _appProject = project;
    } else if (project != _appProject) {
      _appKept = false;
    }
    return Stack(
      fit: StackFit.expand,
      children: [
        if (_appKept)
          Offstage(
            key: ValueKey(_appProject),
            offstage: !showApp,
            child: TickerMode(
              enabled: showApp,
              child: Column(children: [AppBuilder()]),
            ),
          ),
        if (!showApp) Column(children: [_tab()]),
      ],
    );
  }

  Widget _tab() {
    if (vm.tabsState.data[0]) return EmbeddedCodeBuilder();
    if (vm.tabsState.data[2]) return Connection();
    if (vm.tabsState.data[3]) return Firmware();
    if (vm.tabsState.data[4]) return Broker();
    return Expanded(child: _startScreen());
  }

  Widget _startScreen() => Builder(
    builder: (context) => EmptyState(
      icon: Icons.memory,
      title: 'Welcome to OmniWire',
      hint: 'Create a project to start wiring up your microcontroller.',
      actions: [
        FilledButton.icon(
          onPressed: () => unawaited(
            runProjectAction(context, vm, ProjectMenuAction.create),
          ),
          icon: const Icon(Icons.add),
          label: const Text('New project'),
        ),
        OutlinedButton.icon(
          onPressed: () =>
              unawaited(runProjectAction(context, vm, ProjectMenuAction.open)),
          icon: const Icon(Icons.folder_open),
          label: const Text('Open project'),
        ),
      ],
    ),
  );
}
