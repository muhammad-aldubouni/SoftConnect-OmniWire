import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:omni_wire/core/enums/board.dart';
import 'package:omni_wire/core/enums/logical_operation.dart';
import 'package:omni_wire/domain/entities/code_block.dart';
import 'package:omni_wire/domain/entities/component.dart';
import 'package:omni_wire/domain/entities/condition_group.dart';
import 'package:omni_wire/domain/entities/project.dart';
import 'package:omni_wire/domain/entities/workflow.dart';
import 'package:omni_wire/domain/models/component_model.dart';
import 'package:omni_wire/services/code_generator/code_generator_service_imp.dart';

Component servo(String id, String pin) {
  final component = ComponentModel.fromJson(
    jsonDecode(File('../components/component_file.json').readAsStringSync())
        as Map<String, dynamic>,
  ).toEntity().getCopy(id);
  component.setup.selections.first.value = pin;
  component.setup.selections.last.value = '90';
  return component;
}

CodeBlock filled(CodeBlock block, String value) {
  final copy = block.getCopy('');
  copy.selections.single.value = value;
  return copy;
}

/// Two servos and: (servo 1 at 90 AND servo 2 at 45) OR servo 2 at 10.
Project project(Board board, {String pin = '13', String angle = '90'}) {
  final one = servo('1', pin);
  final two = servo('2', board == Board.esp32 ? '14' : '12');
  return Project(
    name: 'demo',
    path: '/demo',
    board: board,
    components: [one, two],
    controls: [],
    sections: [],
    workflows: [
      Workflow(
        name: 'sweep \\',
        actions: [filled(one.actions.first, '180')],
        conditions: ConditionGroup(
          operation: LogicalOperation.or,
          conditions: [
            ConditionGroup(
              conditions: [
                filled(one.triggers.first, angle),
                filled(two.triggers.first, '45'),
              ],
            ),
            filled(two.triggers.first, '10'),
          ],
        ),
      ),
    ],
  );
}

void main() {
  final generator = CodeGeneratorServiceImp();

  test('generates a sketch for both boards', () {
    for (final (board, include) in [
      (Board.esp32, '#include <ESP32Servo.h>'),
      (Board.arduinoUno, '#include <Servo.h>'),
    ]) {
      final result = generator.generate(project(board));
      expect(result.errorMessage, '');
      final sketch = result.data!;
      expect(include.allMatches(sketch), hasLength(1));
      expect(
        sketch,
        stringContainsInOrder(['Servo servo_1;', 'Servo servo_2;']),
      );
      expect(sketch, contains(RegExp(r'servo_2_pin = 1[24];')));
      expect(sketch, contains('bool c1 = false, c2 = false, c3 = false;'));
      expect(sketch, contains('if(servo_2_angle == 45){'));
      expect(sketch, contains('c2 = true;'));
      expect(sketch, contains('if ((c1 && c2) || c3) {'));
      expect(sketch, contains('      servo_1_angle = 180;'));
      expect(sketch, contains('//   '));
      // For compiling the output by hand.
      final out = Platform.environment['SKETCH_DIR'];
      if (out != null) {
        File('$out/${board.name}.ino').writeAsStringSync(sketch);
      }
    }
  });

  test('uses the code written for the board', () {
    final base = project(Board.arduinoUno);
    final action = base.workflows.single.actions.first;
    base.workflows.single.actions[0] = CodeBlock(
      name: action.name,
      code: action.code,
      selections: action.selections,
      boardCode: {
        Board.arduinoUno: [r'uno($act1_1);'],
      },
    );
    expect(generator.generate(base).data, contains('uno(180);'));
  });

  test('explains what is wrong', () {
    void fails(Project input, String message) {
      final result = generator.generate(input);
      expect(result.data, isNull);
      expect(result.errorMessage, contains(message));
    }

    // Pin 33 exists on the ESP32 only.
    expect(generator.generate(project(Board.esp32, pin: '33')).error, isFalse);
    fails(project(Board.arduinoUno, pin: '33'), 'Arduino Uno choice');
    fails(project(Board.esp32, pin: ''), 'Choose a value');
    for (final angle in ['181', 'NaN', '1); reboot(']) {
      fails(project(Board.esp32, angle: angle), 'number from 0:180');
    }
    final emptyGroup = project(Board.esp32);
    emptyGroup.workflows.single.conditions.conditions.add(ConditionGroup());
    fails(emptyGroup, 'empty condition group');
    final noCodeBlock = project(Board.esp32);
    noCodeBlock.workflows.single.conditions.conditions.add(
      CodeBlock(name: 'bad', code: ['true'], selections: []),
    );
    fails(noCodeBlock, 'no <code_block>');
  });
}
