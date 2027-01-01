import 'dart:convert';

import 'package:omni_wire/domain/entities/board.dart';
import 'package:omni_wire/domain/entities/app_controls.dart';
import 'package:omni_wire/domain/entities/connection_settings.dart';
import 'package:omni_wire/domain/entities/room.dart';
import 'package:omni_wire/core/enums/logical_operation.dart';
import 'package:omni_wire/domain/entities/code_block.dart';
import 'package:omni_wire/domain/entities/condition_group.dart';
import 'package:omni_wire/domain/entities/project.dart';
import 'package:omni_wire/domain/entities/result.dart';
import 'package:omni_wire/domain/entities/selection.dart';
import 'package:omni_wire/domain/entities/workflow.dart';
import 'package:omni_wire/services/code_generator/code_generator_service.dart';
import 'package:omni_wire/domain/entities/wifi_family.dart';
import 'package:omni_wire/services/wifi/wifi_service.dart';
import 'package:omni_wire/services/wifi/wifi_service_imp.dart';

class CodeGeneratorServiceImp implements CodeGeneratorService {
  CodeGeneratorServiceImp([WifiService? wifi])
    : wifi = wifi ?? WifiServiceImp.instance;

  final WifiService wifi;

  @override
  Result<String> generate(Project project) {
    try {
      return Result(_sketch(project), false, '');
    } on _Invalid catch (error) {
      return Result(null, true, error.message);
    } catch (error) {
      return Result(null, true, 'Could not generate code: $error');
    }
  }

  String _sketch(Project project) {
    final board = project.board;
    final libraries = <String>{};
    final includes = <String>{};
    final globals = <String>[];
    final setup = <String>[];

    for (final component in project.components) {
      final support = component.boards[board.name];
      if (support == null) {
        throw _Invalid(
          '${component.componentName} does not support ${board.label}.',
        );
      }
      for (final library in support.libraries) {
        libraries.add('//   ${library.name}: ${library.url ?? 'built in'}');
      }
      includes.addAll(support.includes);
      for (final block in component.globals) {
        globals.addAll(_lines(block, board));
      }
      setup.addAll(_lines(component.setup, board));
    }

    final controls = appControls(project);
    final used = <String>{
      for (final block in workflowBlocks(project)) ...controlsUsedBy(block),
    };
    final online = used.isNotEmpty;
    if (online) {
      if (board.wifi == null) {
        throw _Invalid(
          '${board.label} has no Wi-Fi, so it cannot use the app\'s controls.',
        );
      }
      for (final id in used) {
        if (!controls.containsKey(id)) {
          throw _Invalid('A workflow uses $id, which is no longer in the app.');
        }
      }
      _checkAnalogPins(project);
    }

    final loop = [
      if (online) ...['omniStayConnected();', 'omniMqtt.loop();'],
      for (final workflow in project.workflows)
        ..._workflow(workflow, board, controls),
      // Cleared last, so that every workflow sees a change.
      for (final id in used) 'app_${id}_changed = false;',
    ];
    if (online) {
      final WifiFamily family;
      try {
        family = wifi.byName(board.wifi!);
      } on FormatException catch (error) {
        throw _Invalid(
          'The app\'s controls are not supported yet on ${board.label}. '
          '${error.message}',
        );
      }
      includes.addAll([...family.includes, '#include <PubSubClient.h>']);
      libraries.add(
        '//   PubSubClient: https://github.com/knolleary/pubsubclient',
      );
      globals.addAll(_network(family, used, controls));
      setup.addAll([
        'Serial.begin(115200);',
        ...family.start,
        '#if OMNI_SECURE',
        ...family.secureSetup,
        '#endif',
        'omniMqtt.setServer(OMNI_HOST, OMNI_PORT);',
        'omniMqtt.setCallback(omniReceive);',
        'omniMqtt.setKeepAlive(60);',
        'omniMqtt.setSocketTimeout(5);',
      ]);
    }

    final sketch = [
      '// ${_comment(project.name)} for ${board.label}',
      if (libraries.isNotEmpty) ...['// Libraries to install:', ...libraries],
      '',
      ...includes,
      '',
      ...globals,
      '',
      'void setup() {',
      ..._indent(setup),
      '}',
      '',
      'void loop() {',
      ..._indent(loop),
      '}',
      '',
    ].join('\n');

    final leftover = RegExp(r'<id>|<code_block>').firstMatch(sketch);
    if (leftover != null) {
      throw _Invalid('A code block still contains ${leftover[0]}.');
    }
    return sketch;
  }

  @override
  bool usesApp(Project project) =>
      workflowBlocks(project).any((block) => controlsUsedBy(block).isNotEmpty);

  @override
  Result<String> connectionHeader(ConnectionSettings settings, String device) {
    final problem = settings.problem;
    if (problem != null) return Result(null, true, problem);
    return Result(
      [
        '#define OMNI_WIFI_NAME ${_literal(settings.wifiName)}',
        '#define OMNI_WIFI_PASSWORD ${_literal(settings.wifiPassword)}',
        '#define OMNI_HOST ${_literal(settings.host.trim())}',
        '#define OMNI_PORT ${int.parse(settings.port.trim())}',
        '#define OMNI_USER ${_literal(settings.username)}',
        '#define OMNI_PASSWORD ${_literal(settings.password)}',
        '#define OMNI_PREFIX ${_literal('devices/$device/')}',
        '#define OMNI_SECURE ${settings.secure ? 1 : 0}',
        if (settings.secure)
          '#define OMNI_CA ${_literal(settings.caCertificate)}',
        '',
      ].join('\n'),
      false,
      '',
    );
  }

  /// [text] as a C string. Anything but plain ASCII is written in octal, which
  /// unlike hex cannot swallow the character after it.
  String _literal(String text) {
    final out = StringBuffer('"');
    for (final byte in utf8.encode(text)) {
      // Not quotes, backslashes or "?", which can form a trigraph.
      final plain =
          byte >= 32 && byte < 127 && !const [34, 63, 92].contains(byte);
      out.write(
        plain
            ? String.fromCharCode(byte)
            : '\\${byte.toRadixString(8).padLeft(3, '0')}',
      );
    }
    return '$out"';
  }

  /// Wi-Fi, the broker and one variable pair per control. Nothing here waits,
  /// so the other workflows keep running while offline.
  List<String> _network(
    WifiFamily family,
    Set<String> used,
    Map<String, CodeBlock> controls,
  ) => [
    '#include "connection.h"',
    '#if OMNI_SECURE',
    ...family.secureClient,
    '#else',
    ...family.plainClient,
    '#endif',
    'PubSubClient omniMqtt(omniNet);',
    '',
    for (final id in used) ...[
      'String app_${id}_value;',
      'bool app_${id}_changed = false;',
    ],
    '',
    'void omniReceive(char* topic, byte* payload, unsigned int length) {',
    '  String id = String(topic + strlen(OMNI_PREFIX));',
    '  String value;',
    '  for (unsigned int i = 0; i < length; i++) value += (char)payload[i];',
    for (final id in used) ...[
      '  if (id == "$id") {',
      // A button says the same thing on every press.
      controlType(controls[id]!) == 'button'
          ? '    app_${id}_changed = true;'
          : '    if (value != app_${id}_value) app_${id}_changed = true;',
      '    app_${id}_value = value;',
      '  }',
    ],
    '}',
    '',
    'void omniStayConnected() {',
    '  static unsigned long tried = 0;',
    for (final line in family.beforeConnect) '  $line',
    '  if (omniMqtt.connected() || WiFi.status() != WL_CONNECTED) return;',
    '  if (tried && millis() - tried < 5000) return;',
    '  tried = millis();',
    '  String id = "board-" + ${family.boardId};',
    '  if (omniMqtt.connect(id.c_str(), OMNI_USER, OMNI_PASSWORD)) {',
    '    omniMqtt.subscribe(OMNI_PREFIX "#", 1);',
    '    Serial.println("Connected to the broker.");',
    '  } else {',
    '    Serial.print("Could not connect to the broker, state ");',
    '    Serial.println(omniMqtt.state());',
    '  }',
    '}',
  ];

  /// Some chips cannot read some pins while Wi-Fi is on.
  void _checkAnalogPins(Project project) {
    final board = project.board;
    for (final block in workflowBlocks(project)) {
      if (!block.codeFor(board).any((l) => l.contains('analogRead('))) {
        continue;
      }
      for (final selection in block.selections) {
        if (selection.range == 'selection' &&
            board.noAnalogWithWifi.contains(selection.value)) {
          throw _Invalid(
            'Pin ${selection.value} in "${block.name}" cannot be read while '
            'Wi-Fi is on. ${board.analogHint}',
          );
        }
      }
    }
  }

  /// Each trigger sets a flag, then the flags are combined with AND / OR.
  List<String> _workflow(
    Workflow workflow,
    Board board,
    Map<String, CodeBlock> controls,
  ) {
    final isEmpty = workflow.conditions.conditions.isEmpty;
    if (isEmpty && workflow.actions.isEmpty) return [];
    if (workflow.actions.isEmpty) {
      throw _Invalid('Workflow "${workflow.name}" has no actions.');
    }

    final flags = <String>[];
    final triggers = <String>[];

    String expression(ConditionGroup group) {
      // An empty AND would run the actions on every loop.
      if (group.conditions.isEmpty) {
        throw _Invalid(
          'Workflow "${workflow.name}" has an empty condition group.',
        );
      }
      final operator = group.operation == LogicalOperation.and ? '&&' : '||';
      return group.conditions
          .map((condition) {
            if (condition is ConditionGroup) {
              return '(${expression(condition)})';
            }
            final trigger = condition as CodeBlock;
            final flag = 'c${flags.length + 1}';
            flags.add(flag);
            final lines = _lines(trigger, board, controls);
            if (!lines.any((line) => line.contains('<code_block>'))) {
              throw _Invalid('Trigger "${trigger.name}" has no <code_block>.');
            }
            // Braces keep variables declared by one trigger away from the next.
            triggers.addAll([
              '{',
              ..._indent([
                for (final line in lines)
                  line.replaceAll('<code_block>', '$flag = true;'),
              ]),
              '}',
            ]);
            return flag;
          })
          .join(' $operator ');
    }

    final condition = expression(workflow.conditions);
    return [
      '{ // ${_comment(workflow.name)}',
      ..._indent([
        'bool ${flags.map((flag) => '$flag = false').join(', ')};',
        ...triggers,
        'if ($condition) {',
        ..._indent([
          for (final action in workflow.actions)
            ..._lines(action, board, controls),
        ]),
        '}',
      ]),
      '}',
    ];
  }

  /// The block's code for [board] with every selected value filled in.
  /// [controls] is given for workflows only; setup cannot read the app.
  List<String> _lines(
    CodeBlock block,
    Board board, [
    Map<String, CodeBlock>? controls,
  ]) {
    final values = {
      for (final selection in block.selections)
        selection.replace: _value(block, selection, board, controls),
    };
    var code = block.codeFor(board).join('\n');
    if (controls != null) {
      // A control's own setting, read now so that editing it takes effect.
      code = code.replaceAllMapped(RegExp(r'@([a-z][a-z_]*_\d+)\.(\w+)@'), (
        match,
      ) {
        final control = controls[match[1]];
        if (control == null) {
          throw _Invalid(
            'A workflow uses ${match[1]}, which is no longer in the app.',
          );
        }
        return _literal(controlSetting(control, match[2]!));
      });
    }
    if (values.isNotEmpty) {
      // One pass, longest first, so "$a" cannot eat the start of "$ab".
      final tokens = values.keys.toList()
        ..sort((a, b) => b.length.compareTo(a.length));
      code = code.replaceAllMapped(
        RegExp(tokens.map(RegExp.escape).join('|')),
        (match) => values[match[0]]!,
      );
    }
    return code.split('\n');
  }

  String _value(
    CodeBlock block,
    Selection selection,
    Board board,
    Map<String, CodeBlock>? controls,
  ) {
    final value = selection.value.trim();
    final where = '"${selection.name}" in "${block.name}"';
    if (value.isEmpty) throw _Invalid('Choose a value for $where.');

    if (selection.inputType == 'range') {
      if (selection.range == 'selection') {
        final items = selection.itemsFor(board) ?? const [];
        if (!items.any((item) => item.$1 == value)) {
          throw _Invalid('$value is not a ${board.label} choice for $where.');
        }
        return value;
      }
      final bounds = selection.range?.split(':').map(num.tryParse).toList();
      if (bounds != null && bounds.length == 2 && !bounds.contains(null)) {
        if (controls != null && value.startsWith('@')) {
          final id = value.substring(1);
          if (!controls.containsKey(id)) {
            throw _Invalid(
              '$where follows $id, which is no longer in the app.',
            );
          }
          return 'constrain(app_${id}_value.toInt(), '
              '${bounds[0]}L, ${bounds[1]}L)';
        }
        final number = num.tryParse(value);
        // Written this way so that NaN fails too.
        if (number == null || !(number >= bounds[0]! && number <= bounds[1]!)) {
          throw _Invalid('$where must be a number from ${selection.range}.');
        }
        return '$number'; // "010" would be octal in C++
      }
    }
    // Values go straight into C++, so unknown kinds are refused, not pasted.
    throw _Invalid('Unknown input type or range for $where.');
  }

  /// A newline or trailing backslash would break out of a // comment.
  String _comment(String text) => text.replaceAll(RegExp(r'[\r\n\\]'), ' ');

  List<String> _indent(List<String> lines) => [
    for (final line in lines) '  ${line.replaceAll('\t', '  ')}',
  ];
}

class _Invalid implements Exception {
  _Invalid(this.message);

  final String message;
}
