import 'package:omni_wire/domain/entities/room.dart';
import 'package:omni_wire/domain/entities/app_controls.dart';
import "package:omni_wire/core/themeing/themes.dart";
import "package:omni_wire/domain/entities/code_block.dart";
import "package:omni_wire/domain/entities/condition_group.dart";
import "package:omni_wire/domain/entities/workflow.dart";
import "package:omni_wire/presentation/widgets/block_menu.dart";
import "package:omni_wire/presentation/widgets/button.dart";
import "package:omni_wire/presentation/widgets/empty_state.dart";
import "package:omni_wire/presentation/widgets/glass.dart";
import "package:omni_wire/presentation/viewmodels/embedded_code_builder_viewmodel.dart";
import "package:state_shell/material.dart";
import "package:google_fonts/google_fonts.dart";
import 'package:omni_wire/presentation/widgets/condition_group_view.dart';
import 'package:omni_wire/presentation/widgets/code_block_view.dart';

Widget workflowCanvas(EmbeddedCodeBuilderViewmodel vm) {
  final workflows = vm.project!.workflows;
  return GlassPanel(
    child: ListView(
      padding: const EdgeInsets.all(14),
      children: [
        Align(
          alignment: Alignment.centerLeft,
          child: Button(label: 'Add Workflow', onPressed: vm.addWorkflow),
        ),
        if (workflows.isEmpty)
          const Padding(
            padding: EdgeInsets.only(top: 80),
            child: EmptyState(
              icon: Icons.account_tree_outlined,
              title: 'No workflows yet',
              hint: 'Add components on the right, then add a workflow.',
            ),
          ),
        for (final workflow in workflows) _workflow(vm, workflow),
      ],
    ),
  );
}

Widget _title(String text, Color color, [IconData? icon]) => Padding(
  padding: const EdgeInsets.only(bottom: 10),
  child: Row(
    spacing: 6,
    children: [
      if (icon != null) Icon(icon, size: 16, color: color),
      Flexible(
        child: Text(
          text,
          style: GoogleFonts.jetBrainsMono(
            fontSize: 14,
            fontWeight: FontWeight.bold,
            color: color,
          ),
        ),
      ),
    ],
  ),
);

Widget _workflow(EmbeddedCodeBuilderViewmodel vm, Workflow workflow) {
  return Container(
    key: ObjectKey(workflow),
    margin: const EdgeInsets.symmetric(vertical: 12),
    padding: const EdgeInsets.all(14),
    decoration: cardBox(),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(child: _title(workflow.name, EnterpriseColors.textBright)),
            IconButton(
              tooltip: 'Delete workflow',
              icon: Icon(
                Icons.delete_outline,
                color: EnterpriseColors.textMuted,
              ),
              onPressed: () => vm.removeWorkflow(workflow),
            ),
          ],
        ),
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          spacing: 16,
          children: [
            Expanded(
              flex: 6,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  _title('WHEN', EnterpriseColors.when, Icons.bolt),
                  _group(vm, workflow.conditions, null),
                ],
              ),
            ),
            Expanded(
              flex: 4,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                spacing: 10,
                children: [
                  _title(
                    'THEN',
                    EnterpriseColors.actionAccent,
                    Icons.play_arrow,
                  ),
                  for (final action in workflow.actions)
                    _block(vm, action, () => vm.removeAction(workflow, action)),
                  Align(
                    alignment: Alignment.centerLeft,
                    child: BlockMenu<CodeBlock>(
                      label: 'Add Action',
                      items: [
                        for (final component in vm.project!.components)
                          ...component.actions,
                      ],
                      nameOf: (block) => block.name,
                      onSelected: (block) => vm.addAction(workflow, block),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ],
    ),
  );
}

Widget _group(
  EmbeddedCodeBuilderViewmodel vm,
  ConditionGroup group,
  ConditionGroup? parent,
) => ConditionGroupView(
  key: ObjectKey(group),
  operation: group.operation,
  onToggle: () => vm.toggleOperation(group),
  onAddGroup: () => vm.addGroup(group),
  onRemove: parent == null ? null : () => vm.removeCondition(parent, group),
  addCondition: BlockMenu<CodeBlock>(
    label: 'Add Condition',
    items: [
      for (final component in vm.project!.components) ...component.triggers,
      ...controlTriggers(vm.project!),
    ],
    nameOf: (block) => readableName(vm.project!, block.name),
    onSelected: (block) => vm.addCondition(group, block),
  ),
  childs: [
    for (final child in group.conditions)
      if (child is ConditionGroup)
        _group(vm, child, group)
      else
        _block(vm, child as CodeBlock, () => vm.removeCondition(group, child)),
  ],
);

Widget _block(
  EmbeddedCodeBuilderViewmodel vm,
  CodeBlock block,
  VoidCallback onRemove,
) => CodeBlockView(
  key: ObjectKey(block),
  codeBlock: block,
  title: readableName(vm.project!, block.name),
  sources: [
    for (final control in appControls(vm.project!).values)
      // A choice is a word, which a number field cannot follow.
      if (controlType(control) != 'choice')
        (control.name, controlLabel(control)),
  ],
  board: vm.project!.board,
  onChanged: vm.setValue,
  onRemove: onRemove,
);
