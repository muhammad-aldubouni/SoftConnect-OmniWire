import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:omni_wire/domain/models/code_block_model.dart';

/// The template's control types must read like any other code block.
void main() {
  test('control types are code blocks', () {
    final types = jsonDecode(
      File('../app_template/assets/control_types.json').readAsStringSync(),
    ) as List<dynamic>;
    final blocks = [
      for (final type in types)
        CodeBlockModel.fromJson(type as Map<String, dynamic>).toEntity(),
    ];
    expect(blocks.map((block) => block.name), [
      'switch',
      'slider',
      'button',
      'stepper',
      'choice',
      'hold',
      'app',
    ]);
    for (final selection in blocks.expand((block) => block.selections)) {
      // `text` is new: the IDE's editor learns it with the designer.
      expect(selection.inputType, anyOf('range', 'text'));
    }
  });
}
