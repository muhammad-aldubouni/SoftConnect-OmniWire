import 'dart:async';

import 'package:state_shell/material.dart';
import 'package:omni_wire/core/services_registeration.dart';
import 'package:omni_wire/core/themeing/themes.dart';
import 'package:omni_wire/presentation/viewmodels/app_builder_viewmodel.dart';
import 'package:omni_wire/presentation/viewmodels/designer_viewmodel.dart';
import 'package:omni_wire/presentation/widgets/designer_panel.dart';
import 'package:omni_wire/presentation/viewmodels/ide_shell_viewmodel.dart';
import 'package:omni_wire/presentation/widgets/app_preview_canvas.dart';
import 'package:omni_wire/presentation/widgets/empty_state.dart';
import 'package:omni_wire/presentation/widgets/side_bar.dart';

class AppBuilder extends StatefulWidget {
  const AppBuilder({super.key});

  @override
  State<AppBuilder> createState() => _AppBuilderState();
}

class _AppBuilderState extends State<AppBuilder> {
  late final AppBuilderViewModel viewModel;
  final IdeShellViewmodel shell = serviceContainer.get();
  final DesignerViewmodel designer = serviceContainer.get();

  @override
  void initState() {
    super.initState();
    viewModel = serviceContainer.get<AppBuilderViewModel>();
    // Another project can be opened while this tab is showing.
    shell.addListener(_start);
    // After this frame: start() notifies, and the progress bar listens.
    WidgetsBinding.instance.addPostFrameCallback((_) => _start());
  }

  bool _hidden = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // Back on this tab: a preview that failed or stopped gets another try.
    final visible = TickerMode.valuesOf(context).enabled;
    if (visible && _hidden) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _start();
      });
    }
    _hidden = !visible;
  }

  void _start() {
    setState(() {}); // a first project replaces the empty state
    unawaited(viewModel.start());
  }

  @override
  void dispose() {
    shell.removeListener(_start);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    Theme.of(context); // repaint when the theme changes
    if (!viewModel.hasProject) {
      return const Expanded(
        child: EmptyState(
          icon: Icons.phone_iphone,
          title: 'No project open',
          hint: 'Create or open a project to build its app.',
        ),
      );
    }
    return Expanded(
      child: Container(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(EnterpriseColors.radius),
          color: EnterpriseColors.bg,
        ),
        child: Row(
          children: [
            Expanded(
              child: ListenableBuilder(
                listenable: viewModel,
                builder: (context, child) => AppPreviewCanvas(
                  previewUrl: viewModel.previewUrl,
                  isLoading: viewModel.isStarting,
                  error: viewModel.previewError?.toString(),
                  onReload: viewModel.hotReloadOrStart,
                ),
              ),
            ),
            for (final (title, panel) in [
              ('App Components', roomsPanel),
              ('Properties', propertiesPanel),
            ])
              buildRightSidebar(
                context,
                title: title,
                // The app's controls are known once the preview has made it.
                child: ListenableBuilder(
                  listenable: Listenable.merge([viewModel, designer]),
                  builder: (context, _) => panel(context, designer),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
