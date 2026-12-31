import 'package:google_fonts/google_fonts.dart';
import 'package:omni_wire/core/themeing/themes.dart';
import 'package:omni_wire/domain/entities/component.dart';
import 'package:omni_wire/presentation/viewmodels/embedded_code_builder_viewmodel.dart';
import 'package:omni_wire/presentation/widgets/block_menu.dart';
import 'package:omni_wire/presentation/widgets/code_block_view.dart';
import 'package:omni_wire/presentation/widgets/empty_state.dart';
import 'package:state_shell/material.dart';

/// The project's components and their setup values.
Widget componentPanel(EmbeddedCodeBuilderViewmodel vm) {
  return ListView(
    children: [
      Align(
        alignment: Alignment.centerLeft,
        child: BlockMenu<Component>(
          label: 'Add Component',
          items: vm.available,
          nameOf: (component) =>
              component.componentName.replaceAll('_<id>', ''),
          onSelected: vm.addComponent,
        ),
      ),
      if (vm.project!.components.isEmpty)
        const Padding(
          padding: EdgeInsets.only(top: 40),
          child: EmptyState(
            icon: Icons.developer_board,
            title: 'No components',
            hint: 'Add the parts wired to your board.',
          ),
        ),
      for (final component in vm.project!.components)
        Padding(
          key: ObjectKey(component),
          padding: const EdgeInsets.only(top: 14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                spacing: 6,
                children: [
                  Icon(
                    Icons.developer_board,
                    size: 16,
                    color: EnterpriseColors.textBright,
                  ),
                  Expanded(
                    child: Text(
                      component.componentName,
                      style: GoogleFonts.jetBrainsMono(
                        color: EnterpriseColors.textBright,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 6),
              // The setup block's remove button removes the component.
              CodeBlockView(
                codeBlock: component.setup,
                board: vm.project!.board,
                onChanged: vm.setValue,
                onRemove: () => vm.removeComponent(component),
              ),
            ],
          ),
        ),
    ],
  );
}
