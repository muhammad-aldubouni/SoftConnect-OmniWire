import 'dart:async';
import 'package:flutter/material.dart';
import 'package:omni_wire/core/services_registeration.dart';
import 'package:omni_wire/core/themeing/themes.dart';
import 'package:omni_wire/presentation/viewmodels/app_builder_viewmodel.dart';
import 'package:omni_wire/presentation/widgets/app_preview_canvas.dart';
import 'package:omni_wire/presentation/widgets/side_bar.dart';

class AppBuilder extends StatefulWidget {
  const AppBuilder({super.key});

  @override
  State<AppBuilder> createState() => _AppBuilderState();
}

class _AppBuilderState extends State<AppBuilder> {
  late final AppBuilderViewModel viewModel;

  @override
  void initState() {
    super.initState();
    viewModel = serviceContainer.get<AppBuilderViewModel>();
    unawaited(viewModel.start());
  }

  //@override
  // void dispose() {
  //   //viewModel.dispose();
  //   super.dispose();
  // }

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Container(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(40),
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
            buildRightSidebar(context),
            buildRightSidebar(context),
          ],
        ),
      ),
    );
  }
}
