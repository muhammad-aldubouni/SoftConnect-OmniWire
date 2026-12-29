import 'package:omni_wire/core/enums/board.dart';
import 'package:omni_wire/domain/models/selection_model.dart';
import 'package:omni_wire/domain/entities/code_block.dart';

class CodeBlockModel {
  final String name;
  final List<String> code;
  final List<SelectionModel> selections;
  final Map<Board, List<String>> boardCode;
  CodeBlockModel({
    required this.name,
    required this.code,
    required this.selections,
    this.boardCode = const {},
  });

  static CodeBlockModel fromJson(Map<String, dynamic> json) => CodeBlockModel(
    name: json['name'] as String,
    code: _lines(json['code']),
    boardCode:
        (json['board_code'] as Map<String, dynamic>?)?.map(
          (board, lines) =>
              MapEntry(Board.values.byName(board), _lines(lines)),
        ) ??
        {},
    selections:
        (json['selections'] as List<dynamic>?)
            ?.map(
              (item) => SelectionModel.fromJson(item as Map<String, dynamic>),
            )
            .toList() ??
        [],
  );

  static List<String> _lines(Object? code) =>
      (code as List<dynamic>).map((item) => item.toString()).toList();

  static CodeBlockModel fromEntity(CodeBlock codeBlock) {
    return CodeBlockModel(
      code: codeBlock.code,
      boardCode: codeBlock.boardCode,
      name: codeBlock.name,
      selections: codeBlock.selections.map(SelectionModel.fromEntity).toList(),
    );
  }

  Map<String, dynamic> toJson() => {
    'name': name,
    'code': code,
    if (boardCode.isNotEmpty)
      'board_code': boardCode.map((board, lines) => MapEntry(board.name, lines)),
    'selections': selections.map((selection) => selection.toJson()).toList(),
  };

  CodeBlock toEntity() => CodeBlock(
    name: name,
    code: List<String>.from(code),
    boardCode: boardCode,
    selections: selections.map((selection) => selection.toEntity()).toList(),
  );
}
