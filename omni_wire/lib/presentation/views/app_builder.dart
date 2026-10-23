import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:omni_wire/core/services/di/services_registeration.dart';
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
    viewModel.start();
  }

  @override
  void dispose() {
    viewModel.dispose();
    super.dispose();
  }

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
                builder: (context, child) =>
                    AppPreviewCanvas(preview: _buildPreviewContent()),
              ),
            ),
            buildRightSidebar(context),
          ],
        ),
      ),
    );
  }

  Widget _buildPreviewContent() {
    if (viewModel.compilationError != null) {
      return _buildCompilationError();
    }

    if (viewModel.preview != null) {
      return viewModel.preview!;
    }

    if (viewModel.isCompiling) {
      return Center(
        child: CircularProgressIndicator(color: EnterpriseColors.selected),
      );
    }

    return _buildCompilationError();
  }

  Widget _buildCompilationError() {
    final error = viewModel.compilationError;
    final details = error == null
        ? 'No preview widget was returned.'
        : '$error\n\n${viewModel.compilationStackTrace ?? ''}';

    return ColoredBox(
      color: const Color(0xFF211416),
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: SelectableText(
          'Unable to compile the app preview.\n\n'
          'Expected ${viewModel.sourceConfig.entryFunction}() in '
          '${viewModel.sourceConfig.sourceDirectory}/'
          '${viewModel.sourceConfig.entryFile} to return a Flutter Widget.\n\n'
          '$details',
          style: GoogleFonts.jetBrainsMono(
            fontSize: 10,
            color: const Color(0xFFFFA6A6),
          ),
        ),
      ),
    );
  }
}
