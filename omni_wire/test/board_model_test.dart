import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:omni_wire/core/enums/board.dart';
import 'package:omni_wire/domain/entities/code_block.dart';
import 'package:omni_wire/domain/entities/component.dart';
import 'package:omni_wire/domain/entities/condition_group.dart';
import 'package:omni_wire/domain/entities/project.dart';
import 'package:omni_wire/domain/entities/room.dart';
import 'package:omni_wire/domain/entities/workflow.dart';
import 'package:omni_wire/domain/models/component_model.dart';
import 'package:omni_wire/domain/models/project_model.dart';

Component loadServo() => ComponentModel.fromJson(
  jsonDecode(File('../components/component_file.json').readAsStringSync())
      as Map<String, dynamic>,
).toEntity();

void main() {
  test('the servo component has code and pins for every board', () {
    final servo = loadServo().getCopy('1');
    for (final board in Board.values) {
      expect(servo.boards[board]!.includes, isNotEmpty);
      expect(servo.setup.selections.first.itemsFor(board), isNotEmpty);
      expect(servo.setup.codeFor(board).join(), isNot(contains('<id>')));
    }
    expect(servo.boards[Board.arduinoUno]!.includes, ['#include <Servo.h>']);
  });

  test('a saved project keeps the code of both boards', () {
    final block = CodeBlock(
      name: 'blink <id>',
      code: ['shared <id>'],
      boardCode: {
        Board.arduinoUno: ['uno <id>'],
      },
      selections: [],
    ).getCopy('1');
    final project = Project(
      name: 'p',
      path: '/p',
      board: Board.esp32,
      components: [loadServo()],
      workflows: [
        Workflow(
          name: 'w',
          actions: [block],
          conditions: ConditionGroup(
            conditions: [
              ConditionGroup(conditions: [block]),
            ],
          ),
        ),
      ],
      controls: [],
      sections: [
        Room('Hall', [block]),
      ],
    );

    final loaded = ProjectModel.fromJson(
      jsonDecode(jsonEncode(ProjectModel.fromEntity(project).toJson()))
          as Map<String, dynamic>,
    ).toEntity();

    final workflow = loaded.workflows.single;
    final group = workflow.conditions.conditions.single as ConditionGroup;
    for (final saved in [
      workflow.actions.single,
      group.conditions.single as CodeBlock,
      loaded.sections.single.controls.single,
    ]) {
      expect(saved.codeFor(Board.esp32), ['shared 1']);
      expect(saved.codeFor(Board.arduinoUno), ['uno 1']);
    }
    expect(
      loaded.components.single.boards[Board.esp32]!.libraries.single.url,
      'https://github.com/madhephaestus/ESP32Servo',
    );
    final pins = loaded.components.single.setup.selections.first;
    expect(pins.itemsFor(Board.arduinoUno)!.first.$1, '2');
  });

  test('rooms saved before they had names still open', () {
    final rooms = ProjectModel.fromJson({
      'name': 'p',
      'path': '/p',
      'sections': [
        [
          {'name': 'switch_1', 'code': <String>[]},
        ],
      ],
    }).toEntity().sections;
    expect(rooms.single.name, 'Room 1');
    expect(rooms.single.controls.single.name, 'switch_1');
  });

  test('a missing board loads as ESP32 and an unknown one is rejected', () {
    final json = <String, dynamic>{'name': 'p', 'path': '/p'};
    expect(ProjectModel.fromJson(json).board, Board.esp32);
    expect(
      () => ProjectModel.fromJson({...json, 'board': 'pic16'}),
      throwsArgumentError,
    );
  });
}
