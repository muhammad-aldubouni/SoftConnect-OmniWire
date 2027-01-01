import 'package:omni_wire/domain/entities/selection.dart';

class SelectionModel {
  final String name;
  final String replace;
  final String inputType;
  final String? range;
  final List<(String, String)>? items;
  final String value;
  final Map<String, List<(String, String)>> boardItems;
  final String? pins;

  SelectionModel({
    required this.name,
    required this.replace,
    required this.inputType,
    required this.range,
    required this.items,
    required this.value,
    this.boardItems = const {},
    this.pins,
  });

  static SelectionModel fromJson(Map<String, dynamic> json) => SelectionModel(
    name: json['name'] as String,
    replace: json['replace'] as String,
    inputType: json['input_type'] as String,
    range: json['range'] as String?,
    items: _itemsFromJson(json['items']),
    boardItems:
        (json['board_items'] as Map<String, dynamic>?)?.map(
          (board, items) => MapEntry(board, _itemsFromJson(items)!),
        ) ??
        {},
    pins: json['pins'] as String?,
    value: json["value"] as String,
  );

  static List<(String, String)>? _itemsFromJson(Object? items) =>
      (items as List<dynamic>?)?.map((entry) {
        final list = entry as List<dynamic>;
        return (list[0] as String, list[1] as String);
      }).toList();

  static List<List<String>>? _itemsToJson(List<(String, String)>? items) =>
      items?.map((entry) => [entry.$1, entry.$2]).toList();

  Map<String, dynamic> toJson() => {
    'name': name,
    'replace': replace,
    'input_type': inputType,
    'range': range,
    'items': _itemsToJson(items),
    if (boardItems.isNotEmpty)
      'board_items': boardItems.map(
        (board, items) => MapEntry(board, _itemsToJson(items)),
      ),
    if (pins != null) 'pins': pins,
    'value': value,
  };

  Selection toEntity() => Selection(
    name: name,
    replace: replace,
    inputType: inputType,
    range: range,
    items: items,
    value: value,
    boardItems: boardItems,
    pins: pins,
  );

  factory SelectionModel.fromEntity(Selection selection) => SelectionModel(
    name: selection.name,
    replace: selection.replace,
    inputType: selection.inputType,
    range: selection.range,
    items: selection.items,
    value: selection.value,
    boardItems: selection.boardItems,
    pins: selection.pins,
  );
}
