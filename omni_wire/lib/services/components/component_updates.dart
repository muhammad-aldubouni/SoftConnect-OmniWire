import 'dart:convert';

import 'package:omni_wire/domain/entities/code_block.dart';
import 'package:omni_wire/domain/entities/component.dart';
import 'package:omni_wire/domain/entities/condition_group.dart';
import 'package:omni_wire/domain/entities/project.dart';
import 'package:omni_wire/domain/models/component_model.dart';

/// A project's component that the library has another version of. [problem]
/// says why it cannot be taken.
typedef ComponentUpdate = ({Component old, Component next, String? problem});

String componentKind(String name) =>
    name.replaceFirst(RegExp(r'_(\d+|<id>)$'), '');

List<ComponentUpdate> componentUpdates(
  Project project,
  List<Component> library,
) => [
  for (final component in project.components)
    for (final template in library.where(
      (t) =>
          componentKind(t.componentName) ==
          componentKind(component.componentName),
    ))
      if (template.getCopy(component.componentName.split('_').last)
          case final next when _definition(next) != _definition(component))
        (
          old: component,
          next: next,
          problem: _problem(project, component, next),
        ),
];

/// Everything but the values chosen in the project.
String _definition(Component component) => jsonEncode(
  ComponentModel.fromEntity(component).toJson(),
  toEncodable: (item) => (item as dynamic).toJson(),
).replaceAll(RegExp(r'"value":"(\\.|[^"\\])*"'), '');

Iterable<CodeBlock> _used(Project project) sync* {
  Iterable<CodeBlock> inside(Object? node) => switch (node) {
    CodeBlock block => [block],
    ConditionGroup group => group.conditions.expand(inside),
    _ => const [],
  };
  for (final workflow in project.workflows) {
    yield* inside(workflow.conditions);
    yield* workflow.actions;
  }
}

Set<String> _names(Component component) => {
  for (final block in [...component.triggers, ...component.actions]) block.name,
};

String? _problem(Project project, Component old, Component next) {
  if (!next.boards.containsKey(project.board.name)) {
    return 'The new version does not support ${project.board.label}.';
  }
  final gone = _used(project)
      .map((block) => block.name)
      .where(_names(old).difference(_names(next)).contains)
      .toSet();
  return gone.isEmpty
      ? null
      : 'A workflow uses "${gone.join('", "')}", which the new version no '
            'longer has.';
}

/// Takes the new version, keeping the values chosen in the project.
void applyComponentUpdate(Project project, ComponentUpdate update) {
  final (:old, :next, :problem) = update;
  if (problem != null) return;

  CodeBlock carried(CodeBlock from, CodeBlock to) {
    final copy = to.getCopy('');
    final values = {for (final s in from.selections) s.replace: s.value};
    for (final selection in copy.selections) {
      selection.value = values[selection.replace] ?? selection.value;
    }
    return copy;
  }

  final blocks = {
    for (final block in [...next.triggers, ...next.actions]) block.name: block,
  };
  final owned = _names(old);
  CodeBlock swapped(CodeBlock block) =>
      owned.contains(block.name) ? carried(block, blocks[block.name]!) : block;
  void walk(ConditionGroup group) {
    for (final (index, node) in group.conditions.indexed.toList()) {
      if (node is CodeBlock) group.conditions[index] = swapped(node);
      if (node is ConditionGroup) walk(node);
    }
  }

  for (final workflow in project.workflows) {
    walk(workflow.conditions);
    for (final (index, action) in workflow.actions.indexed.toList()) {
      workflow.actions[index] = swapped(action);
    }
  }
  final setup = carried(old.setup, next.setup);
  project.components[project.components.indexOf(old)] = Component(
    componentName: next.componentName,
    boards: next.boards,
    globals: next.globals,
    setup: setup,
    actions: next.actions,
    triggers: next.triggers,
  );
}
