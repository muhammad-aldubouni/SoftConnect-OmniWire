import 'dart:convert';

/// What is on screen, read from assets/screen.json.
class Screen {
  Screen(this.device, this.rooms, [this.app = const {}, this.login]);

  /// The login OmniWire made for this app, used until another is typed.
  final ({String address, String username, String password})? login;

  /// The title, top card and layout, as set in the IDE.
  final Map<String, String> app;

  /// The app's own setting, or [fallback] when it is not set or left empty.
  String setting(String name, String fallback) {
    final value = app[name] ?? '';
    return value.isEmpty ? fallback : value;
  }

  /// Controls publish to `devices/<device>/<control id>`.
  final String device;
  final List<Room> rooms;

  static Screen parse(String json) {
    final map = jsonDecode(json) as Map<String, dynamic>;
    return Screen(
      map['device'] as String,
      [
        for (final room in map['rooms'] as List)
          Room(room['name'] as String, [
            for (final control in room['controls'] as List)
              Control((control as Map).cast<String, String>()),
          ]),
      ],
      (map['app'] as Map? ?? const {}).cast<String, String>(),
      switch (map['login']) {
        {
          'address': final String address,
          'username': final String username,
          'password': final String password,
        } =>
          (address: address, username: username, password: password),
        _ => null,
      },
    );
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
