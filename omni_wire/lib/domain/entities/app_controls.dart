import 'package:omni_wire/domain/entities/code_block.dart';
import 'package:omni_wire/domain/entities/condition_group.dart';
import 'package:omni_wire/domain/entities/project.dart';
import 'package:omni_wire/domain/entities/room.dart';
import 'package:omni_wire/domain/entities/selection.dart';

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
  return name.replaceAllMapped(RegExp(r'\b[a-z]+_\d+\b'), (match) {
    final control = controls[match[0]];
    return control == null ? match[0]! : controlLabel(control);
  });
}

/// The triggers the app's controls offer.
List<CodeBlock> controlTriggers(Project project) => [
  for (final MapEntry(key: id, value: control) in appControls(project).entries)
    ...switch (controlType(control)) {
      'switch' => [
        _trigger('$id is on', 'app_${id}_value == @$id.on@'),
        _trigger('$id is off', 'app_${id}_value == @$id.off@'),
        _trigger('$id changes', 'app_${id}_changed'),
      ],
      'hold' => [
        _trigger('$id is held', 'app_${id}_value == @$id.on@'),
        _trigger('$id is released', 'app_${id}_value == @$id.off@'),
        _trigger('$id changes', 'app_${id}_changed'),
      ],
      'choice' => [
        _trigger('$id changes', 'app_${id}_changed'),
        for (var i = 1; i <= 4; i++)
          if (controlSetting(control, 'option$i') case final option
              when option.isNotEmpty)
            _trigger('$id is $option', 'app_${id}_value == @$id.option$i@'),
      ],
      'slider' || 'stepper' => [
        _trigger('$id changes', 'app_${id}_changed'),
        for (final (word, sign) in [('above', '>'), ('below', '<')])
          _trigger(
            '$id is $word',
            'app_${id}_value.length() && app_${id}_value.toFloat() $sign \$level',
            level: true,
          ),
      ],
      'button' => [_trigger('$id is pressed', 'app_${id}_changed')],
      _ => <CodeBlock>[],
    },
];

CodeBlock _trigger(String name, String condition, {bool level = false}) =>
    CodeBlock(
      name: name,
      code: ['if ($condition) {', '\t<code_block>', '}'],
      selections: [
        if (level)
          Selection(
            name: 'Value',
            replace: r'$level',
            inputType: 'range',
            range: '-100000:100000',
            items: const [],
            value: '',
          ),
      ],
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
    for (final match in RegExp(r'\bapp_([a-z]+_\d+)_').allMatches(line))
      match[1]!,
  for (final selection in block.selections)
    if (selection.value.startsWith('@')) selection.value.substring(1),
};
