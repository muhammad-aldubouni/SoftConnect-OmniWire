import 'package:omni_wire/domain/entities/board.dart';

class Selection {
  final String name;
  final String replace;
  final String inputType;
  final String? range;
  String value;
  final List<(String, String)>? items;

  /// Choices for boards that differ from [items].
  final Map<String, List<(String, String)>> boardItems;

  /// The board's group of pins to offer, such as `servo`.
  final String? pins;

  Selection({
    required this.name,
    required this.replace,
    required this.inputType,
    required this.range,
    required this.items,
    required this.value,
    this.boardItems = const {},
    this.pins,
  });

  List<(String, String)>? itemsFor(Board board) =>
      boardItems[board.name] ?? board.pins[pins] ?? items;

  Selection getCopy(String id) => Selection(
    name: name.replaceAll('<id>', id),
    replace: replace.replaceAll('<id>', id),
    inputType: inputType,
    range: range,
    items: items,
    boardItems: boardItems,
    pins: pins,
    value: value,
  );
}
