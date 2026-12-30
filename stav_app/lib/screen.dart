import 'dart:convert';

/// What is on screen, read from assets/screen.json.
class Screen {
  Screen(this.device, this.rooms);

  /// Controls publish to `devices/<device>/<control id>`.
  final String device;
  final List<Room> rooms;

  static Screen parse(String json) {
    final map = jsonDecode(json) as Map<String, dynamic>;
    return Screen(map['device'] as String, [
      for (final room in map['rooms'] as List)
        Room(room['name'] as String, [
          for (final control in room['controls'] as List)
            Control((control as Map).cast<String, String>()),
        ]),
    ]);
  }
}

class Room {
  Room(this.name, this.controls);

  final String name;
  final List<Control> controls;
}

/// One control and its settings, as listed in assets/control_types.json.
class Control {
  Control(this.settings);

  final Map<String, String> settings;

  /// Fixed once made: the topic uses it, so renaming the label changes nothing.
  String get id => settings['id']!;
  String get type => settings['type']!;
  String get label => settings['label'] ?? id;

  String text(String name, String fallback) => settings[name] ?? fallback;
  double number(String name, double fallback) =>
      double.tryParse(settings[name] ?? '') ?? fallback;
}
