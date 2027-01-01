import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:omni_wire/domain/entities/board.dart';
import 'package:omni_wire/domain/entities/selection.dart';
import 'package:omni_wire/services/boards/boards_service_imp.dart';

void main() {
  late Directory folder;
  late BoardsServiceImp boards;

  setUp(() {
    folder = Directory.systemTemp.createTempSync('omni-boards-');
    // The built-in ones only: the folder may hold others.
    for (final name in ['esp32', 'arduinoUno']) {
      File('../boards/$name.json').copySync('${folder.path}/$name.json');
    }
    boards = BoardsServiceImp(folder: folder.path);
  });
  tearDown(() => folder.deleteSync(recursive: true));

  const nano = Board(
    name: 'nano',
    order: 3,
    label: 'Arduino Nano',
    fqbn: 'arduino:avr:nano',
    pins: {
      'servo': [('3', 'PWM')],
    },
  );

  test('a new board file is a new board, with its own pins', () {
    expect(boards.save(nano).errorMessage, '');
    expect(boards.all.map((b) => b.name), ['esp32', 'arduinoUno', 'nano']);
    final pin = Selection(
      name: 'Pin',
      replace: 'p',
      inputType: 'range',
      range: 'selection',
      items: const [],
      value: '',
      pins: 'servo',
    );
    expect(pin.itemsFor(boards.byName('nano')), [('3', 'PWM')]);
    expect(pin.itemsFor(boards.byName('arduinoUno'))!.length, 12);
  });

  test('built-in boards and unsafe values are refused', () {
    Board board({String name = 'x', String fqbn = 'a:b:c', String? url}) =>
        Board(name: name, order: 9, label: 'X', fqbn: fqbn, indexUrl: url);
    for (final bad in [
      board(name: 'esp32'),
      board(name: '../escape'),
      board(fqbn: 'arduino'),
      board(url: 'http://example.com/i.json'),
      board(url: 'https://a/i.json,https://b/i.json'),
    ]) {
      expect(boards.save(bad).error, isTrue, reason: bad.name);
    }
    expect(boards.all, hasLength(2));
  });

  test('a missing board says which file is wanted', () {
    expect(
      () => boards.byName('pico'),
      throwsA(predicate((e) => '$e'.contains('"pico"'))),
    );
  });

  test('a broken file is skipped and said so, not fatal', () {
    File('${folder.path}/pico.json').writeAsStringSync('{ "label": ');
    expect(boards.all.map((b) => b.name), ['esp32', 'arduinoUno']);
    expect(boards.broken.keys, ['pico']);
    expect(
      () => boards.byName('pico'),
      throwsA(predicate((e) => '$e'.contains('Could not load'))),
    );
  });
}
