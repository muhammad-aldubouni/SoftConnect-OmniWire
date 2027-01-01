/// A microcontroller board, described by a file in `boards/`.
class Board {
  const Board({
    required this.name,
    required this.order,
    required this.label,
    required this.fqbn,
    this.indexUrl,
    this.wifi,
    this.pins = const {},
    this.noAnalogWithWifi = const [],
    this.analogHint = '',
  });

  /// The file's name, and how projects and components refer to the board.
  final String name;

  /// Where it stands in lists.
  final int order;
  final String label;

  /// What arduino-cli calls this board.
  final String fqbn;

  /// Where arduino-cli finds the core, when it is not one of Arduino's own.
  final String? indexUrl;

  /// Which connection code to generate for it. Null has no Wi-Fi.
  final String? wifi;

  /// Named groups of pins with a note for each, such as `servo`.
  final Map<String, List<(String, String)>> pins;

  /// Pins that cannot be read as analog while Wi-Fi is on, and what to use.
  final List<String> noAnalogWithWifi;
  final String analogHint;

  /// The arduino-cli core that builds it.
  String get core => fqbn.split(':').take(2).join(':');

  // Every read of the file gives another object.
  @override
  bool operator ==(Object other) => other is Board && other.name == name;

  @override
  int get hashCode => name.hashCode;
}
