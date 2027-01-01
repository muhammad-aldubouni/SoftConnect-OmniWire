import 'package:omni_wire/domain/entities/code_block.dart';
import 'package:omni_wire/domain/entities/condition_group.dart';
import 'package:omni_wire/domain/entities/project.dart';
import 'package:omni_wire/domain/entities/room.dart';

// How the firmware sees the app's controls. A control `slider_2` is the
// variables `app_slider_2_value` and `app_slider_2_changed`; `@slider_2.on@`
// in code is that control's "on" setting; a value of `@slider_2` in a
// setting means "whatever the control says now".

/// The app's controls by id.
Map<String, CodeBlock> appControls(Project project) => {
  for (final room in project.sections)
    for (final control in room.controls) control.name: control,
};

String controlSetting(CodeBlock control, String name) =>
    control.selections.where((s) => s.replace == name).firstOrNull?.value ?? '';

String controlLabel(CodeBlock control) {
  final label = controlSetting(control, 'label');
  return label.isEmpty ? control.name : label;
}

/// [name] with control ids swapped for their current labels.
String readableName(Project project, String name) {
  final controls = appControls(project);
  return name.replaceAllMapped(RegExp(r'\b[a-z][a-z_]*_\d+\b'), (match) {
    final control = controls[match[0]];
    return control == null ? match[0]! : controlLabel(control);
  });
}

/// The triggers the project's controls offer, made from those listed for each
/// kind of control. `<id>` is the control, and `{setting}` in a name is that
/// setting's value; a trigger naming an empty setting is left out.
List<CodeBlock> controlTriggers(
  Project project,
  Map<String, List<CodeBlock>> kinds,
) => [
  for (final MapEntry(key: id, value: control) in appControls(project).entries)
    for (final trigger in kinds[controlType(control)] ?? const <CodeBlock>[])
      if (_filled(control, trigger.name.replaceAll('<id>', id))
          case final name?)
        _named(name, trigger.getCopy(id)),
];

/// [name] with each `{setting}` filled in, or null when one is empty.
String? _filled(CodeBlock control, String name) {
  var empty = false;
  final filled = name.replaceAllMapped(RegExp(r'\{(\w+)\}'), (match) {
    final value = controlSetting(control, match[1]!);
    empty = empty || value.isEmpty;
    return value;
  });
  return empty ? null : filled;
}

CodeBlock _named(String name, CodeBlock block) => CodeBlock(
  name: name,
  code: block.code,
  boardCode: block.boardCode,
  selections: block.selections,
);

/// Every code block the project's workflows use.
Iterable<CodeBlock> workflowBlocks(Project project) sync* {
  Iterable<CodeBlock> inside(Object? node) sync* {
    if (node is CodeBlock) yield node;
    if (node is ConditionGroup) {
      for (final child in node.conditions) {
        yield* inside(child);
      }
    }
  }

  for (final workflow in project.workflows) {
    yield* inside(workflow.conditions);
    yield* workflow.actions;
  }
}

/// The ids of the controls [block] reads.
Set<String> controlsUsedBy(CodeBlock block) => {
  for (final line in [
    ...block.code,
    ...block.boardCode.values.expand((l) => l),
  ])
    for (final match in RegExp(r'\bapp_([a-z][a-z_]*_\d+)_').allMatches(line))
      match[1]!,
  for (final selection in block.selections)
    if (selection.value.startsWith('@')) selection.value.substring(1),
};
