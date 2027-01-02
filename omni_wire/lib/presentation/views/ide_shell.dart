import 'package:omni_wire/presentation/views/library.dart';
import 'package:omni_wire/presentation/viewmodels/boards_viewmodel.dart';
import 'package:omni_wire/presentation/viewmodels/wifi_viewmodel.dart';
import 'package:omni_wire/presentation/viewmodels/components_viewmodel.dart';
import 'package:omni_wire/presentation/viewmodels/controls_viewmodel.dart';
import 'package:omni_wire/presentation/viewmodels/notifications_viewmodel.dart';
import 'package:omni_wire/presentation/viewmodels/toolchain_viewmodel.dart';
import 'package:omni_wire/presentation/viewmodels/appearance_viewmodel.dart';
import 'package:omni_wire/presentation/views/about.dart';
import 'package:omni_wire/presentation/views/deploy.dart';
import 'package:omni_wire/presentation/views/app_export.dart';
import 'package:omni_wire/presentation/views/appearance.dart';
import 'package:omni_wire/presentation/widgets/glass.dart';
import 'package:omni_wire/presentation/widgets/product_logo.dart';
import 'package:omni_wire/presentation/widgets/sidebar_nav.dart';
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
import 'package:omni_wire/presentation/views/tools.dart';

class IDEShell extends StatefulWidget {
  const IDEShell({super.key});

  @override
  State<IDEShell> createState() => _IDEShellState();
}

class _IDEShellState extends State<IDEShell> {
  late final IdeShellViewmodel vm;
  final AppearanceViewmodel appearance = serviceContainer.get();
  late final AppLifecycleListener _lifecycle;
  bool _appKept = false;
  bool _warned = false;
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
        // Both, so that one that fails does not keep the other from saving.
        final boards = serviceContainer.get<BoardsViewmodel>().saveAll();
        final parts = serviceContainer.get<ComponentsViewmodel>().saveAll();
        final wifi = serviceContainer.get<WifiViewmodel>().saveAll();
        if ((!boards || !parts || !wifi) && !_warned) {
          _warned = true;
          serviceContainer.get<NotificationsViewmodel>().error(
            'Something edited in the Library could not be saved. Close '
            'again to leave without it.',
          );
          return AppExitResponse.cancel;
        }
        await serviceContainer.get<AppPreviewRunnerService>().stop();
        await serviceContainer.get<ControlsViewmodel>().leave();
        await serviceContainer.get<BrokerService>().stop();
        return AppExitResponse.exit;
      },
    );
    super.initState();
    // After the first frame, so that the notice slides in.
    WidgetsBinding.instance.addPostFrameCallback((_) => _offerTools());
  }

  void _offerTools() {
    if (serviceContainer.get<ToolchainViewmodel>().ready) return;
    serviceContainer.get<NotificationsViewmodel>().offer(
      'The tools OmniWire builds with are not installed.',
      'Install',
      () {
        vm.viewTools();
        updateTools();
      },
    );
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
    return Backdrop(
      child: ListenableBuilder(
        listenable: appearance,
        builder: (context, _) => Stack(
          children: [
            Padding(
              padding: const EdgeInsets.all(12),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                spacing: 12,
                children: [
                  SizedBox(
                    width: 208,
                    child: Observer(
                      notifier: vm.tabsState,
                      builder: _navigation,
                    ),
                  ),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      spacing: 12,
                      children: [
                        buildCanvasHeader(context, vm),
                        ProgressStrip(
                          firmware: serviceContainer.get(),
                          preview: serviceContainer.get(),
                        ),
                        Expanded(
                          child: Observer(
                            notifier: vm.tabsState,
                            builder: _body,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            Positioned(
              // On the right: the app preview, drawn above Flutter, would hide
              // a notice in the middle.
              top: 80,
              right: 24,
              child: NotificationHost(vm: serviceContainer.get()),
            ),
          ],
        ),
      ),
    );
  }

  bool _shown(int tab) => vm.tabsState.data[tab];

  bool get _inSettings =>
      _shown(2) ||
      _shown(4) ||
      _shown(5) ||
      _shown(6) ||
      _shown(7) ||
      _shown(8) ||
      _shown(10);

  Widget _navigation() => GlassPanel(
    padding: const EdgeInsets.all(12),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 4,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(4, 4, 4, 10),
          child: Align(alignment: Alignment.centerLeft, child: ProductLogo()),
        ),
        navHeading('Work'),
        NavItem(
          'Controller Behavior',
          Icons.account_tree,
          _shown(0),
          vm.viewEmbeddedCodeBuilder,
        ),
        NavItem(
          'App Builder',
          Icons.phone_android,
          _shown(1),
          vm.viewAppBuilder,
        ),
        NavItem('Firmware', Icons.memory, _shown(3), vm.viewFirmware),
        NavItem('Library', Icons.widgets_outlined, _shown(9), vm.viewLibrary),
        const Spacer(),
        NavItem(
          'Settings',
          Icons.settings_outlined,
          _inSettings,
          vm.viewConnection,
        ),
      ],
    ),
  );

  /// App Builder, once opened, stays alive behind the other tabs: its preview
  /// keeps the page, scroll position and zoom. Another project drops it.
  Widget _body() {
    final showApp = _shown(1);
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
        // Like App Builder, no entrance: its preview cannot follow one.
        if (_shown(9))
          const Library()
        else if (!showApp)
          _entering(_inSettings ? _settings() : _workTab()),
      ],
    );
  }

  /// A short rise and fade when a page opens. App Builder has none: its
  /// preview is drawn above Flutter and cannot follow.
  Widget _entering(Widget child) => TweenAnimationBuilder<double>(
    key: ValueKey(vm.tabsState.data.indexOf(true)),
    tween: Tween(begin: 0, end: 1),
    duration: appearance.animations && !MediaQuery.disableAnimationsOf(context)
        ? const Duration(milliseconds: 220)
        : Duration.zero,
    curve: Curves.easeOut,
    builder: (context, shown, child) => Opacity(
      opacity: shown,
      child: Transform.translate(
        offset: Offset(0, 8 * (1 - shown)),
        child: child,
      ),
    ),
    child: child,
  );

  Widget _workTab() {
    if (_shown(0)) return Column(children: [EmbeddedCodeBuilder()]);
    if (_shown(3)) return Column(children: [Firmware()]);
    return GlassPanel(child: _startScreen());
  }

  Widget _settings() {
    final (title, page) = _shown(8)
        ? ('Tools', Tools())
        : _shown(7)
        ? ('Deploy', Column(children: [Deploy()]))
        : _shown(10)
        ? ('Export app', Column(children: [AppExport()]))
        : _shown(4)
        ? ('Broker', Column(children: [Broker()]))
        : _shown(5)
        ? ('Appearance', Appearance())
        : _shown(6)
        ? ('About', About())
        : ('Connection', Column(children: [Connection()]));
    return Row(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 12,
      children: [
        SizedBox(
          width: 190,
          child: GlassPanel(
            padding: const EdgeInsets.all(12),
            child: ListView(
              children: [
                navHeading('This project'),
                NavItem('Connection', Icons.wifi, _shown(2), vm.viewConnection),
                NavItem('Broker', Icons.dns_outlined, _shown(4), vm.viewBroker),
                NavItem(
                  'Deploy',
                  Icons.cloud_upload_outlined,
                  _shown(7),
                  vm.viewDeploy,
                ),
                NavItem(
                  'Export app',
                  Icons.ios_share,
                  _shown(10),
                  vm.viewAppExport,
                ),
                navHeading('OmniWire'),
                NavItem(
                  'Appearance',
                  Icons.palette_outlined,
                  _shown(5),
                  vm.viewAppearance,
                ),
                NavItem('Tools', Icons.build_outlined, _shown(8), vm.viewTools),
                NavItem('About', Icons.info_outline, _shown(6), vm.viewAbout),
              ],
            ),
          ),
        ),
        Expanded(
          child: GlassPanel(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 16, 20, 12),
                  child: Text(
                    title,
                    style: TextStyle(
                      color: EnterpriseColors.textBright,
                      fontSize: 20,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
                Expanded(child: page),
              ],
            ),
          ),
        ),
      ],
    );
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
