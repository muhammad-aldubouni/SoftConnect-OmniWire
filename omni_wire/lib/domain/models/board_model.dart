import 'package:omni_wire/domain/entities/board.dart';

class BoardModel {
  static Board fromJson(String name, Map<String, dynamic> json) => Board(
    name: name,
    order: json['order'] as int? ?? 100,
    label: json['label'] as String,
    fqbn: json['fqbn'] as String,
    indexUrl: json['index_url'] as String?,
    wifi: json['wifi'] as String?,
    pins: {
      for (final MapEntry(:key, :value)
          in (json['pins'] as Map<String, dynamic>? ?? {}).entries)
        key: [
          for (final pin in value as List) (pin[0] as String, pin[1] as String),
        ],
    },
    noAnalogWithWifi: List<String>.from(
      json['no_analog_with_wifi'] as List? ?? const [],
    ),
    analogHint: json['analog_hint'] as String? ?? '',
  );

  static Map<String, dynamic> toJson(Board board) => {
    'order': board.order,
    'label': board.label,
    'fqbn': board.fqbn,
    if (board.indexUrl != null) 'index_url': board.indexUrl,
    if (board.wifi != null) 'wifi': board.wifi,
    'pins': board.pins.map(
      (group, pins) => MapEntry(group, [
        for (final (pin, note) in pins) [pin, note],
      ]),
    ),
    if (board.noAnalogWithWifi.isNotEmpty)
      'no_analog_with_wifi': board.noAnalogWithWifi,
    if (board.analogHint.isNotEmpty) 'analog_hint': board.analogHint,
  };
}
