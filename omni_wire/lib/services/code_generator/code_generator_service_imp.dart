import 'package:omni_wire/core/enums/board.dart';
import 'package:omni_wire/core/enums/logical_operation.dart';
import 'package:omni_wire/domain/entities/code_block.dart';
import 'package:omni_wire/domain/entities/condition_group.dart';
import 'package:omni_wire/domain/entities/project.dart';
import 'package:omni_wire/domain/entities/result.dart';
import 'package:omni_wire/domain/entities/selection.dart';
import 'package:omni_wire/domain/entities/workflow.dart';
import 'package:omni_wire/services/code_generator/code_generator_service.dart';

class CodeGeneratorServiceImp implements CodeGeneratorService {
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
      final support = component.boards[board];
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

    final loop = [
      for (final workflow in project.workflows) ..._workflow(workflow, board),
    ];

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

  /// Each trigger sets a flag, then the flags are combined with AND / OR.
  List<String> _workflow(Workflow workflow, Board board) {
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
            final lines = _lines(trigger, board);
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
          for (final action in workflow.actions) ..._lines(action, board),
        ]),
        '}',
      ]),
      '}',
    ];
  }

  /// The block's code for [board] with every selected value filled in.
  List<String> _lines(CodeBlock block, Board board) {
    final values = {
      for (final selection in block.selections)
        selection.replace: _value(block, selection, board),
    };
    var code = block.codeFor(board).join('\n');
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

  String _value(CodeBlock block, Selection selection, Board board) {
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
