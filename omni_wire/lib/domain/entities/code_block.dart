import 'package:omni_wire/domain/entities/board.dart';
import 'package:omni_wire/domain/entities/selection.dart';

class CodeBlock {
  final String name;
  final List<String> code;
  final List<Selection> selections;

  /// Code for boards that need something other than [code].
  final Map<String, List<String>> boardCode;

  CodeBlock({
    required this.name,
    required this.code,
    required this.selections,
    this.boardCode = const {},
  });

  List<String> codeFor(Board board) => boardCode[board.name] ?? code;

  CodeBlock getCopy(String id) => CodeBlock(
    name: name.replaceAll('<id>', id),
    code: _withId(code, id),
    boardCode: boardCode.map(
      (board, lines) => MapEntry(board, _withId(lines, id)),
    ),
    selections: selections.map((selection) => selection.getCopy(id)).toList(),
  );

  static List<String> _withId(List<String> lines, String id) =>
      lines.map((value) => value.replaceAll('<id>', id)).toList();
}
