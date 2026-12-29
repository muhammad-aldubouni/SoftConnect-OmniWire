import 'package:omni_wire/core/enums/board.dart';
class Selection {
  final String name;
  final String replace;
  final String inputType;
  final String? range;
  String value;
  final List<(String, String)>? items;

  /// Choices for boards that differ from [items], such as pins.
  final Map<Board, List<(String, String)>> boardItems;

  Selection({
    required this.name,
    required this.replace,
    required this.inputType,
    required this.range,
    required this.items,
    required this.value,
    this.boardItems = const {},
  });

  List<(String, String)>? itemsFor(Board board) => boardItems[board] ?? items;

  Selection getCopy(String id) => Selection(
    name: name.replaceAll('<id>', id),
    replace: replace.replaceAll('<id>', id),
    inputType: inputType,
    range: range,
    items: items,
    boardItems: boardItems,
    value: value,
  );
}
