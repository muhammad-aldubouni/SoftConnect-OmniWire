import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:omni_wire/domain/entities/component_draft.dart';
import 'package:omni_wire/services/components/component_updates.dart';
import 'package:omni_wire/services/code_generator/code_generator_service_imp.dart';
import 'package:omni_wire/services/components/components_service_imp.dart';
import 'package:omni_wire/services/firmware/firmware_service_imp.dart';

import 'boards.dart';

void main() {
  late Directory folder;
  late ComponentsServiceImp parts;

  setUp(() {
    folder = Directory.systemTemp.createTempSync('omni-parts-');
    for (final file in Directory(
      '../components',
    ).listSync().whereType<File>()) {
      file.copySync('${folder.path}/${file.uri.pathSegments.last}');
    }
    parts = ComponentsServiceImp(FirmwareServiceImp(CodeGeneratorServiceImp()))
      ..componentPath = folder.path;
  });
  tearDown(() => folder.deleteSync(recursive: true));

  test('opening a component and saving it changes nothing', () {
    expect(parts.create('relay', base: 'servo').errorMessage, '');
    final before = parts.getComponents().data!;
    expect(parts.save(parts.load('relay').data!).errorMessage, '');
    final after = parts.getComponents().data!;
    final library = [for (final c in before) c];
    // Nothing differs from what a project would have copied before the save.
    for (final component in after) {
      final project = ComponentsServiceImp.everything(component, esp32);
      expect(componentUpdates(project, library), isEmpty);
    }
  });

  test('built-in, duplicate and broken components are refused', () {
    expect(parts.save(parts.load('led').data!).error, isTrue);
    expect(parts.create('led').error, isTrue);
    expect(parts.create('../x').error, isTrue);
    expect(parts.create('relay').errorMessage, '');
    String refused(void Function(ComponentDraft) change) {
      final draft = parts.load('relay').data!;
      change(draft);
      return parts.save(draft).errorMessage;
    }

    expect(
      refused((d) => d.triggers.add(BlockDraft(name: 'r_<id>', code: ';'))),
      contains('<code_block>'),
    );
    expect(refused((d) => d.setup.code = r'x = $pin;'), contains(r'$pin'));
    expect(refused((d) => d.boards.clear()), contains('board'));
    expect(
      refused((d) => d.boards['esp32']!.libraries = '--git-url x'),
      contains('library'),
    );
    expect(parts.getComponents().error, isFalse);
  });

  test('an update keeps the project\'s values and workflows', () {
    parts.create('relay', base: 'led');
    final template = parts.getComponents().data!.firstWhere(
      (c) => c.componentName == 'relay_<id>',
    );
    final project = ComponentsServiceImp.everything(template, esp32);
    project.components.removeLast();
    project.workflows.removeRange(2, project.workflows.length);
    project.components.single.setup.selections.single.value = '14';
    expect(componentUpdates(project, [template]), isEmpty);

    final draft = parts.load('relay').data!;
    draft.actions.first.code = '${draft.actions.first.code}\ndelay(1);';
    expect(parts.save(draft).errorMessage, '');
    final library = parts.getComponents().data!;
    final update = componentUpdates(project, library).single;
    expect(update.problem, isNull);
    applyComponentUpdate(project, update);

    expect(project.components.single.setup.selections.single.value, '14');
    expect(project.workflows.first.actions.first.code, contains('delay(1);'));
    expect(CodeGeneratorServiceImp().generate(project).errorMessage, '');
    expect(componentUpdates(project, library), isEmpty);

    // A block a workflow uses cannot disappear under it.
    final less = parts.load('relay').data!;
    less.actions.removeAt(0);
    parts.save(less);
    final blocked = componentUpdates(
      project,
      parts.getComponents().data!,
    ).single;
    expect(blocked.problem, contains('workflow uses'));
  });

  test('a copied part works on the Uno once ticked', () async {
    for (final base in ['led', 'button']) {
      parts.create('my$base', base: base);
      final draft = parts.load('my$base').data!;
      draft.boards['arduinoUno'] = BoardDraft();
      expect(parts.save(draft).errorMessage, '');
      final checked = await parts.check('my$base');
      expect(checked.errorMessage, '');
      expect(checked.data, isEmpty, reason: base);
    }
  }, timeout: const Timeout(Duration(minutes: 8)));

  test('check compiles two instances for each board', () async {
    parts.create('relay', base: 'led');
    final good = await parts.check('relay');
    expect(good.errorMessage, '');
    expect(good.data, isEmpty);

    // Without <id>, the two instances declare the same variable.
    final draft = parts.load('relay').data!;
    draft.globals.first.code =
        '${draft.globals.first.code}\nint shared;\nint shared;';
    expect(parts.save(draft).errorMessage, '');
    final bad = await parts.check('relay');
    expect(bad.data!.first, 'ESP32:');
  }, timeout: const Timeout(Duration(minutes: 8)));
}
