import 'dart:convert';
import 'dart:io';

import 'package:omni_wire/domain/entities/board.dart';
import 'package:omni_wire/domain/entities/code_block.dart';
import 'package:omni_wire/domain/entities/component.dart';
import 'package:omni_wire/domain/entities/component_draft.dart';
import 'package:omni_wire/services/components/component_updates.dart';
import 'package:omni_wire/domain/entities/condition_group.dart';
import 'package:omni_wire/domain/entities/project.dart';
import 'package:omni_wire/domain/entities/result.dart';
import 'package:omni_wire/domain/entities/workflow.dart';
import 'package:omni_wire/domain/models/component_model.dart';
import 'package:omni_wire/services/boards/boards_service_imp.dart';
import 'package:omni_wire/services/components/component_service.dart';
import 'package:omni_wire/services/firmware/firmware_service.dart';

class ComponentsServiceImp implements ComponentsService {
  ComponentsServiceImp([this.firmware]);

  /// Only [check] needs it.
  final FirmwareService? firmware;

  static const _builtIn = ['servo', 'esp32', 'led', 'timer', 'button'];

  /// Relative to where the IDE runs, as the app template is.
  String componentPath = '../components';

  @override
  Result<List<Component>> getComponents() {
    try {
      return Result(
        [for (final (_, component) in _files()) component],
        false,
        '',
      );
    } on FormatException catch (e) {
      return Result(null, true, e.message);
    } catch (e) {
      return Result(null, true, 'Could not load $componentPath: $e');
    }
  }

  List<(File, Component)> _files() {
    final files =
        Directory(componentPath)
            .listSync()
            .whereType<File>()
            .where((file) => file.path.endsWith('.json'))
            .toList()
          ..sort((a, b) => a.path.compareTo(b.path));
    return [for (final file in files) (file, _read(file))];
  }

  Component _read(File file) {
    try {
      final json = jsonDecode(file.readAsStringSync()) as Map<String, dynamic>;
      final component = ComponentModel.fromJson(json).toEntity();
      // Without it, two instances would share variable names.
      if (!component.componentName.endsWith('_<id>')) {
        throw const FormatException('component_name must end with _<id>');
      }
      return component;
    } catch (e) {
      throw FormatException('Could not load ${file.path}: $e');
    }
  }

  (File, Component) _find(String name) => _files().firstWhere(
    (found) => componentKind(found.$2.componentName) == name,
    orElse: () => throw FormatException('There is no component "$name".'),
  );

  @override
  bool builtIn(String name) => _builtIn.contains(name);

  @override
  Result<String> create(String name, {String? base}) {
    try {
      final id = name.trim().toLowerCase();
      if (!RegExp(r'^[a-z][a-z0-9]*$').hasMatch(id)) {
        return const Result(
          null,
          true,
          'The name takes letters and digits only, starting with a letter.',
        );
      }
      final file = File('$componentPath/$id.json');
      if (file.existsSync() ||
          _files().any((f) => componentKind(f.$2.componentName) == id)) {
        return Result(null, true, 'There is already a component "$id".');
      }
      var text = base == null
          ? _encode({
              'component_name': '${id}_<id>',
              'boards': {
                'esp32': {'libraries': [], 'includes': []},
              },
              'globals': [],
              'setup': {
                'name': 'Setup ${id}_<id>',
                'code': [],
                'selections': [],
              },
              'actions': [],
              'triggers': [],
            })
          : _find(base).$1.readAsStringSync();
      // The copy's variables and blocks take its own name.
      if (base != null) {
        text = text.replaceAll('${base}_<id>', '${id}_<id>');
      }
      file.writeAsStringSync(text);
      return Result(id, false, '');
    } on FormatException catch (e) {
      return Result(null, true, e.message);
    } catch (e) {
      return Result(null, true, 'Could not make the component: $e');
    }
  }

  String _encode(Object? json) =>
      '${const JsonEncoder.withIndent('\t').convert(json)}\n';

  @override
  Result<ComponentDraft> load(String name) {
    try {
      final component = _find(name).$2;
      BlockDraft block(CodeBlock block) => BlockDraft(
        name: block.name,
        code: block.code.join('\n'),
        boardCode: block.boardCode,
        selections: [
          for (final s in block.selections)
            SelectionDraft(
              name: s.name,
              token: s.replace,
              choice: s.range == 'selection',
              pins: s.pins ?? '',
              choices: [
                for (final (value, note) in s.items ?? const [])
                  '$value: $note',
              ].join('\n'),
              range: s.range == 'selection' ? '0:255' : s.range ?? '',
              value: s.value,
              boardItems: s.boardItems,
            ),
        ],
      );
      return Result(
        ComponentDraft(
          name: name,
          boards: {
            for (final MapEntry(:key, :value) in component.boards.entries)
              key: BoardDraft(
                libraries: [
                  for (final l in value.libraries)
                    l.url == null ? l.name : '${l.name} ${l.url}',
                ].join('\n'),
                includes: value.includes.join('\n'),
              ),
          },
          globals: component.globals.map(block).toList(),
          setup: block(component.setup),
          actions: component.actions.map(block).toList(),
          triggers: component.triggers.map(block).toList(),
        ),
        false,
        '',
      );
    } on FormatException catch (e) {
      return Result(null, true, e.message);
    } catch (e) {
      return Result(null, true, 'Could not open the component: $e');
    }
  }

  static List<String> _lines(String text) => [
    for (final line in text.split('\n'))
      if (line.trim().isNotEmpty) line.trim(),
  ];

  Map<String, dynamic> _block(BlockDraft block) => {
    'name': block.name.trim(),
    'code': block.code.isEmpty ? <String>[] : block.code.split('\n'),
    if (block.boardCode.isNotEmpty) 'board_code': block.boardCode,
    'selections': [
      for (final s in block.selections)
        {
          'name': s.name.trim(),
          'replace': s.token.trim(),
          'input_type': 'range',
          'range': s.choice ? 'selection' : s.range.trim(),
          'items': [
            if (s.choice)
              for (final line in _lines(s.choices))
                [
                  line.split(':').first.trim(),
                  line.contains(':')
                      ? line.substring(line.indexOf(':') + 1).trim()
                      : '',
                ],
          ],
          if (s.boardItems.isNotEmpty)
            'board_items': s.boardItems.map(
              (board, items) => MapEntry(board, [
                for (final (value, note) in items) [value, note],
              ]),
            ),
          if (s.choice && s.pins.trim().isNotEmpty) 'pins': s.pins.trim(),
          'value': s.value,
        },
    ],
  };

  /// What would stop the component from working in a project.
  String? _problem(ComponentDraft draft) {
    if (draft.boards.isEmpty) return 'Tick at least one board.';
    for (final support in draft.boards.values) {
      for (final line in _lines(support.libraries)) {
        final parts = line.split(RegExp(r'\s+'));
        // Both reach arduino-cli as arguments.
        if (parts.first.startsWith('-') ||
            parts.length > 2 ||
            (parts.length == 2 && !parts[1].startsWith('https://'))) {
          return 'A library line is its name, then its https:// address if '
              'Arduino does not list it: "$line".';
        }
      }
    }
    final names = <String>{};
    for (final block in [
      ...draft.globals,
      draft.setup,
      ...draft.actions,
      ...draft.triggers,
    ]) {
      if (block.name.trim().isEmpty) return 'Every block needs a name.';
      final tokens = <String>{};
      for (final s in block.selections) {
        final token = s.token.trim();
        final where = '"${s.name}" in "${block.name}"';
        if (!RegExp(r'^\$\w+(<id>)?$').hasMatch(token)) {
          return 'What $where replaces looks like \$pin_<id>.';
        }
        if (!tokens.add(token)) {
          return '$token is used twice in "${block.name}".';
        }
        final lines = [block.code, ...block.boardCode.values.expand((c) => c)];
        if (!lines.any((line) => line.contains(token))) {
          return '$token is not in the code of "${block.name}".';
        }
        if (!s.choice) {
          final bounds = s.range.split(':').map(num.tryParse).toList();
          if (bounds.length != 2 || bounds.contains(null)) {
            return '$where needs a lowest and a highest number.';
          }
        }
      }
      for (final match in RegExp(r'\$\w+(<id>)?').allMatches(block.code)) {
        if (!tokens.contains(match[0])) {
          return '${match[0]} in "${block.name}" has no value to fill it.';
        }
      }
    }
    for (final block in [...draft.actions, ...draft.triggers]) {
      // Two instances are told apart by their blocks' names.
      if (!block.name.contains('<id>')) {
        return 'Put <id> in the name "${block.name}".';
      }
      if (!names.add(block.name.trim())) {
        return 'Two blocks are called "${block.name}".';
      }
    }
    for (final trigger in draft.triggers) {
      if (!trigger.code.contains('<code_block>')) {
        return 'The trigger "${trigger.name}" needs <code_block>, where the '
            'actions go.';
      }
    }
    return null;
  }

  @override
  Result<bool> save(ComponentDraft draft) {
    try {
      if (builtIn(draft.name)) {
        return Result(false, true, '${draft.name} is built in.');
      }
      final problem = _problem(draft);
      if (problem != null) return Result(false, true, problem);
      final json = {
        'component_name': '${draft.name}_<id>',
        'boards': {
          for (final MapEntry(:key, :value) in draft.boards.entries)
            key: {
              'libraries': [
                for (final line in _lines(value.libraries))
                  if (line.split(RegExp(r'\s+')) case final parts)
                    {
                      'name': parts.first,
                      if (parts.length > 1) 'url': parts[1],
                    },
              ],
              'includes': _lines(value.includes),
            },
        },
        'globals': draft.globals.map(_block).toList(),
        'setup': _block(draft.setup),
        'actions': draft.actions.map(_block).toList(),
        'triggers': draft.triggers.map(_block).toList(),
      };
      // A file that cannot be read back would take the whole library down.
      ComponentModel.fromJson(
        jsonDecode(jsonEncode(json)) as Map<String, dynamic>,
      );
      _find(draft.name).$1.writeAsStringSync(_encode(json));
      return const Result(true, false, '');
    } on FormatException catch (e) {
      return Result(false, true, e.message);
    } catch (e) {
      return Result(false, true, 'Could not save the component: $e');
    }
  }

  /// A project that uses every action and trigger, with two instances so that
  /// a variable without `<id>` clashes.
  static Project everything(Component template, Board board) {
    CodeBlock fill(CodeBlock block) {
      final copy = block.getCopy('');
      for (final selection in copy.selections) {
        if (selection.range == 'selection') {
          final items = selection.itemsFor(board);
          if (items == null || items.isEmpty) {
            throw FormatException(
              '"${selection.name}" in "${block.name}" has nothing to choose on '
              '${board.label}.',
            );
          }
          selection.value = items.first.$1;
        } else {
          final bounds = selection.range!.split(':').map(num.parse).toList();
          selection.value = '${(bounds[0] + bounds[1]) ~/ 2}';
        }
      }
      return copy;
    }

    final components = [template.getCopy('1'), template.getCopy('2')];
    for (final component in components) {
      component.setup.selections.setAll(0, fill(component.setup).selections);
    }
    final noop = CodeBlock(name: 'noop', code: [';'], selections: []);
    return Project(
      name: 'check',
      path: '/check',
      board: board,
      components: components,
      controls: [],
      sections: [],
      workflows: [
        for (final component in components) ...[
          for (final (index, trigger) in component.triggers.indexed)
            Workflow(
              name: 'w$index',
              conditions: ConditionGroup(conditions: [fill(trigger)]),
              actions: [
                if (component.actions.isEmpty) noop,
                ...component.actions.map(fill),
              ],
            ),
          // Actions with no trigger to start them are still compiled.
          if (component.triggers.isEmpty && component.actions.isNotEmpty)
            Workflow(
              name: 'actions',
              conditions: ConditionGroup(
                conditions: [
                  CodeBlock(
                    name: 'always',
                    code: ['<code_block>'],
                    selections: [],
                  ),
                ],
              ),
              actions: component.actions.map(fill).toList(),
            ),
        ],
      ],
    );
  }

  @override
  Future<Result<List<String>>> check(String name) async {
    try {
      final component = _find(name).$2;
      final problems = <String>[];
      for (final id in component.boards.keys) {
        final work = Directory.systemTemp.createTempSync('omni-check-');
        try {
          final board = BoardsServiceImp.instance.byName(id);
          final log = <String>[];
          final built = await firmware!.build(
            everything(component, board),
            work.path,
            onLog: log.add,
          );
          if (!built.error) continue;
          problems.addAll([
            '${board.label}:',
            ...log.where((line) => line.contains('error')).take(6),
            built.errorMessage,
            if (log.any((line) => line.contains('not installed')))
              'Install its compiler under Boards.',
          ]);
        } on FormatException catch (e) {
          problems.add(e.message);
        } finally {
          work.deleteSync(recursive: true);
        }
      }
      return Result(problems, false, '');
    } on FormatException catch (e) {
      return Result(null, true, e.message);
    } catch (e) {
      return Result(null, true, 'Could not check the component: $e');
    }
  }
}
