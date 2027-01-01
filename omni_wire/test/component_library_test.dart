import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:omni_wire/domain/entities/project.dart';
import 'package:omni_wire/services/code_generator/code_generator_service_imp.dart';
import 'package:omni_wire/services/components/components_service_imp.dart';

import 'package:omni_wire/services/boards/boards_service_imp.dart';

import 'boards.dart';

const everything = ComponentsServiceImp.everything;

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
      for (final id in component.boards.keys) {
        final board = BoardsServiceImp.instance.byName(id);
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
      for (final template in library.data!) everything(template, esp32),
    ];
    final result = CodeGeneratorServiceImp().generate(
      Project(
        name: 'mixed',
        path: '/mixed',
        board: esp32,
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
