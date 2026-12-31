import 'package:omni_wire/core/services_registeration.dart';
import 'package:omni_wire/core/themeing/themes.dart';
import 'package:omni_wire/presentation/viewmodels/embedded_code_builder_viewmodel.dart';
import 'package:omni_wire/presentation/widgets/component_panel.dart';
import 'package:omni_wire/presentation/widgets/empty_state.dart';
import "package:state_shell/material.dart";
import 'package:omni_wire/presentation/widgets/side_bar.dart';
import 'package:omni_wire/presentation/widgets/workflow_canvas.dart';

class EmbeddedCodeBuilder extends StatelessWidget {
  const EmbeddedCodeBuilder({super.key});

  @override
  Widget build(BuildContext context) {
    Theme.of(context); // repaint when the theme changes
    final vm = serviceContainer.get<EmbeddedCodeBuilderViewmodel>();
    return Expanded(
      child: ListenableBuilder(
        listenable: vm,
        builder: (context, _) => Column(
          children: [
            if (vm.loadError.isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: SelectableText(
                  vm.loadError,
                  style: TextStyle(color: EnterpriseColors.danger),
                ),
              ),
            Expanded(
              child: vm.project == null
                  ? const EmptyState(
                      icon: Icons.folder_open,
                      title: 'No project open',
                      hint:
                          'Create or open one from the menu at the top right.',
                    )
                  : Row(
                      // A new project gets new input fields.
                      key: ObjectKey(vm.project),
                      children: [
                        Expanded(child: workflowCanvas(vm)),
                        buildRightSidebar(
                          context,
                          title: 'Components',
                          child: componentPanel(vm),
                        ),
                      ],
                    ),
            ),
          ],
        ),
      ),
    );
  }
}
