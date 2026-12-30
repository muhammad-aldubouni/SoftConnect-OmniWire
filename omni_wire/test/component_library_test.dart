import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:omni_wire/core/enums/board.dart';
import 'package:omni_wire/domain/entities/code_block.dart';
import 'package:omni_wire/domain/entities/component.dart';
import 'package:omni_wire/domain/entities/condition_group.dart';
import 'package:omni_wire/domain/entities/project.dart';
import 'package:omni_wire/domain/entities/workflow.dart';
import 'package:omni_wire/services/code_generator/code_generator_service_imp.dart';
import 'package:omni_wire/services/components/components_service_imp.dart';

/// Picks the first allowed pin, or the middle of a number range.
CodeBlock fill(CodeBlock block, Board board) {
  final copy = block.getCopy('');
  for (final selection in copy.selections) {
    if (selection.range == 'selection') {
      selection.value = selection.itemsFor(board)!.first.$1;
    } else {
      final bounds = selection.range!.split(':').map(int.parse).toList();
      selection.value = '${(bounds[0] + bounds[1]) ~/ 2}';
    }
  }
  return copy;
}

/// A project that uses every action and trigger of the component, twice over.
Project everything(Component template, Board board) {
  final components = [template.getCopy('1'), template.getCopy('2')];
  for (final component in components) {
    component.setup.selections.setAll(
      0,
      fill(component.setup, board).selections,
    );
  }
  return Project(
    name: 'all',
    path: '/all',
    board: board,
    components: components,
    controls: [],
    sections: [],
    workflows: [
      for (final component in components)
        for (final (index, trigger) in component.triggers.indexed)
          Workflow(
            name: 'w$index',
            conditions: ConditionGroup(conditions: [fill(trigger, board)]),
            actions: [
              for (final action in component.actions) fill(action, board),
              // A component without actions still needs one here.
              if (component.actions.isEmpty)
                CodeBlock(name: 'noop', code: [';'], selections: []),
            ],
          ),
    ],
  );
}

void main() {
  final library = (ComponentsServiceImp()..componentPath = '../components')
      .getComponents();

  test('every component generates for each board it supports', () {
    expect(library.errorMessage, '');
    expect(library.data, hasLength(5));
    for (final component in library.data!) {
      // The canvas tells blocks of different instances apart by name.
      expect(component.componentName, endsWith('_<id>'));
      for (final block in [...component.actions, ...component.triggers]) {
        expect(block.name, contains('<id>'));
      }
      for (final board in component.boards.keys) {
        final result = CodeGeneratorServiceImp().generate(
          everything(component, board),
        );
        expect(result.errorMessage, '');
        // Set SKETCH_DIR to compile these with arduino-cli.
        final out = Platform.environment['SKETCH_DIR'];
        if (out != null) {
          final name =
              '${component.componentName.split('_').first}_${board.name}';
          Directory('$out/$name').createSync(recursive: true);
          File('$out/$name/$name.ino').writeAsStringSync(result.data!);
        }
      }
    }
  });

  test('all components generate together', () {
    final parts = [
      for (final template in library.data!) everything(template, Board.esp32),
    ];
    final result = CodeGeneratorServiceImp().generate(
      Project(
        name: 'mixed',
        path: '/mixed',
        board: Board.esp32,
        components: [for (final part in parts) ...part.components],
        workflows: [for (final part in parts) ...part.workflows],
        controls: [],
        sections: [],
      ),
    );
    expect(result.errorMessage, '');
    final out = Platform.environment['SKETCH_DIR'];
    if (out != null) {
      Directory('$out/mixed_esp32').createSync(recursive: true);
      File('$out/mixed_esp32/mixed_esp32.ino').writeAsStringSync(result.data!);
    }
  });
}
