import 'package:omni_wire/services/app_project/app_project_service_imp.dart';
import 'package:omni_wire/services/app_previewer/app_preview_project_config.dart';

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:omni_wire/domain/entities/app_controls.dart';
import 'package:omni_wire/domain/entities/code_block.dart';
import 'package:omni_wire/domain/entities/component.dart';
import 'package:omni_wire/domain/entities/condition_group.dart';
import 'package:omni_wire/domain/entities/connection_settings.dart';
import 'package:omni_wire/domain/entities/project.dart';
import 'package:omni_wire/domain/entities/room.dart';
import 'package:omni_wire/domain/entities/selection.dart';
import 'package:omni_wire/domain/entities/workflow.dart';
import 'package:omni_wire/services/code_generator/code_generator_service_imp.dart';
import 'package:omni_wire/services/components/components_service_imp.dart';
import 'package:omni_wire/services/connection/connection_service_imp.dart';

import 'boards.dart';

final generator = CodeGeneratorServiceImp();
final kinds = AppProjectServiceImp(AppPreviewProjectConfig())
    .controlTriggers('../app_template')
    .data!;

/// A control as the designer makes one, from the template's own types.
CodeBlock control(String type, int number) {
  final block = AppProjectServiceImp(AppPreviewProjectConfig())
      .controlTypes('../app_template')
      .data!
      .firstWhere((t) => t.name == type)
      .getCopy('');
  return CodeBlock(
    name: '${type}_$number',
    code: block.code,
    selections: block.selections,
  );
}

Component led(int number, String pin) {
  final library = (ComponentsServiceImp()..componentPath = '../components')
      .getComponents();
  final led = library.data!
      .firstWhere((c) => c.componentName == 'led_<id>')
      .getCopy('$number');
  led.setup.selections.first.value = pin;
  return led;
}

/// A slider dims one LED, a button toggles it, a switch drives another.
Project project() {
  final one = led(1, '2');
  final two = led(2, '13');
  final controls = [
    control('switch', 1),
    control('slider', 2),
    control('button', 3),
    control('choice', 4),
    control('hold', 5),
    control('stepper', 6),
  ];
  final project = Project(
    name: 'home',
    path: '/home',
    board: esp32,
    components: [one, two],
    workflows: [],
    controls: [],
    sections: [Room('Hall', controls)],
  );
  CodeBlock trigger(String name) => controlTriggers(
    project,
    kinds,
  ).firstWhere((t) => t.name == name).getCopy('');
  CodeBlock action(Component component, String words) =>
      component.actions.firstWhere((a) => a.name.contains(words)).getCopy('');
  void when(String name, CodeBlock action) => project.workflows.add(
    Workflow(
      name: name,
      conditions: ConditionGroup(conditions: [trigger(name)]),
      actions: [action],
    ),
  );
  final dim = action(one, 'brightness');
  dim.selections.single.value = '@slider_2';
  when('slider_2 changes', dim);
  when('button_3 is pressed', action(one, 'Toggle'));
  when('switch_1 is on', action(two, 'on'));
  when('switch_1 is off', action(two, 'off'));
  // Their own LEDs: a condition like "is off" acts for as long as it is true.
  final three = led(3, '14');
  final four = led(4, '16');
  project.components.addAll([three, four]);
  when('hold_5 is held', action(three, 'on'));
  when('choice_4 is Low', action(four, 'on'));
  final level = action(one, 'brightness');
  level.selections.single.value = '@stepper_6';
  when('stepper_6 changes', level);
  return project;
}

const settings = ConnectionSettings(
  wifiName: 'My "Home"',
  wifiPassword: r'a\b"c??=é',
  host: '192.168.1.10',
  username: 'board',
  password: 'secret',
);

void main() {
  test('each control offers the triggers its settings file lists', () {
    final names = [for (final t in controlTriggers(project(), kinds)) t.name];
    expect(names, containsAll(['switch_1 is on', 'slider_2 is above']));
    // A choice has one for each option filled in, and none for an empty one.
    expect(names.where((name) => name.startsWith('choice_4 is')), [
      'choice_4 is Off',
      'choice_4 is Low',
      'choice_4 is High',
    ]);
  });

  test('only a project that uses the app goes online', () {
    final offline = project()..workflows.clear();
    final sketch = generator.generate(offline);
    expect(sketch.errorMessage, '');
    expect(sketch.data, isNot(contains('WiFi')));
    expect(generator.usesApp(offline), isFalse);
    expect(generator.usesApp(project()), isTrue);
  });

  test('the app logic runs: messages drive the pins', () async {
    final folder = Directory.systemTemp.createTempSync('omni-board-');
    addTearDown(() => folder.deleteSync(recursive: true));
    final sketch = generator.generate(project());
    expect(sketch.errorMessage, '');
    final header = generator.connectionHeader(settings, 'home');
    expect(header.errorMessage, '');
    File('${folder.path}/connection.h').writeAsStringSync(header.data!);
    String send(String id, String value) =>
        'inbox.push_back({"devices/home/$id", "$value"}); loop();';
    File('${folder.path}/main.cpp').writeAsStringSync('''
#include "Arduino.h"
${sketch.data}
int main() {
  setup();
  puts("--- start");
  loop();
  ${send('slider_2', '40')}
  ${send('slider_2', '40')}
  ${send('slider_2', '999')}
  ${send('button_3', 'open')}
  ${send('button_3', 'open')}
  ${send('switch_1', '1')}
  ${send('switch_1', '0')}
  ${send('hold_5', '1')}
  ${send('choice_4', 'Low')}
  ${send('stepper_6', '20')}
}
''');
    final built = await Process.run('g++', [
      '-I',
      'test/arduino_stubs',
      '-I',
      folder.path,
      '${folder.path}/main.cpp',
      '-o',
      '${folder.path}/board',
    ]);
    expect(built.stderr, '');
    final ran = await Process.run('${folder.path}/board', []);
    final [start, after] = (ran.stdout as String).split('--- start\n');

    // The awkward characters arrive as typed.
    expect(start, contains(r'wifi My "Home" a\b"c??=é'));
    expect(start, contains('server 192.168.1.10 1883'));
    expect(after.trim().split('\n'), [
      'login board secret',
      'subscribe devices/home/#',
      // Nothing happens before a message: "is off" is not yet true.
      'message 40', 'pin 2 = 40',
      'message 40', // unchanged, so no action
      'message 999', 'pin 2 = 255', // kept in range
      'message open', 'pin 2 = 0',
      'message open', 'pin 2 = 255', // every press counts
      'message 1', 'pin 13 = 255',
      'message 0', 'pin 13 = 0',
      // "is off" and "is held" act on every pass for as long as they are true.
      'message 1', 'pin 13 = 0', 'pin 14 = 255',
      'message Low', 'pin 13 = 0', 'pin 14 = 255', 'pin 16 = 255',
      'message 20', 'pin 13 = 0', 'pin 14 = 255', 'pin 16 = 255', 'pin 2 = 20',
    ]);
  });

  test('what cannot work is explained', () {
    String error(Project p) => generator.generate(p).errorMessage;

    final gone = project();
    gone.sections.single.controls.removeAt(2);
    expect(error(gone), contains('button_3, which is no longer'));

    final app = project();
    final onUno = Project(
      name: 'u',
      path: '/u',
      board: uno,
      components: [],
      workflows: app.workflows,
      controls: [],
      sections: app.sections,
    );
    expect(error(onUno), contains('no Wi-Fi'));

    final analog = project();
    analog.workflows.first.actions.add(
      CodeBlock(
        name: 'read',
        code: ['analogRead(\$p);'],
        selections: [
          Selection(
            name: 'Pin',
            replace: r'$p',
            inputType: 'range',
            range: 'selection',
            items: const [('25', '')],
            value: '25',
          ),
        ],
      ),
    );
    expect(error(analog), contains('Pin 25'));

    expect(
      generator
          .connectionHeader(
            const ConnectionSettings(
              wifiName: 'w',
              host: 'ws://127.0.0.1:8083',
              username: 'u',
              password: 'p',
            ),
            'home',
          )
          .errorMessage,
      contains('only the server name'),
    );
  });

  test('the connection is saved where only its owner can read it', () {
    final folder = Directory.systemTemp.createTempSync('omni-conn-');
    addTearDown(() => folder.deleteSync(recursive: true));
    final service = ConnectionServiceImp();
    expect(service.load(folder.path).data!.port, '1883');
    expect(service.save(folder.path, settings).error, isFalse);
    expect(service.load(folder.path).data!.wifiPassword, settings.wifiPassword);
    final mode = File('${folder.path}/connection.json').statSync().modeString();
    expect(mode, 'rw-------');
  });
}
