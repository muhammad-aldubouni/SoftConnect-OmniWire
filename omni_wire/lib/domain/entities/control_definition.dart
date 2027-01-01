/// A kind of control, as the control editor works on it.
class ControlInfo {
  const ControlInfo(this.name, this.status);

  final String name;
  final ControlStatus status;

  bool get builtIn => status == ControlStatus.builtIn;
}

enum ControlStatus {
  builtIn('Built-in'),
  draft('Draft'),
  changed('Changed, not published'),
  published('Published');

  const ControlStatus(this.label);

  final String label;
}

enum SettingKind { text, number, list, icon }

/// One setting of a control, edited in the designer.
class ControlSetting {
  ControlSetting({
    required this.label,
    required this.key,
    required this.kind,
    this.value = '',
    this.min = '0',
    this.max = '100',
    this.items = const [],
  });

  String label;

  /// What the widget and the triggers call it.
  String key;
  final SettingKind kind;
  String value;

  /// For a number.
  String min, max;

  /// For a list or an icon: what is sent, and what is shown.
  List<(String, String)> items;
}

/// A condition a workflow can start with.
class ControlTrigger {
  ControlTrigger({
    required this.name,
    required this.condition,
    this.needsValue = false,
    this.custom,
  });

  /// After the control's name: "is on".
  String name;

  /// C++, with `<id>` for the control.
  String condition;

  /// Asks for a number in the workflow, written `$level` in the condition.
  bool needsValue;

  /// A trigger written by hand in another shape, kept as it is.
  final Map<String, dynamic>? custom;
}

class ControlDefinition {
  ControlDefinition(this.name, this.settings, this.triggers);

  final String name;
  final List<ControlSetting> settings;
  final List<ControlTrigger> triggers;
}
