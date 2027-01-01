/// A component as its editor holds it: text, so that a half-typed value is
/// not lost.
class ComponentDraft {
  ComponentDraft({
    required this.name,
    required this.boards,
    required this.globals,
    required this.setup,
    required this.actions,
    required this.triggers,
  });

  /// Without the `_<id>` every component's name ends with.
  final String name;

  /// What each supported board needs, by the board's id.
  final Map<String, BoardDraft> boards;
  final List<BlockDraft> globals;
  final BlockDraft setup;
  final List<BlockDraft> actions;
  final List<BlockDraft> triggers;
}

class BoardDraft {
  BoardDraft({this.libraries = '', this.includes = ''});

  /// One to a line, each with its repository after a space when it has one.
  String libraries;
  String includes;
}

class BlockDraft {
  BlockDraft({
    this.name = '',
    this.code = '',
    List<SelectionDraft>? selections,
    this.boardCode = const {},
  }) : selections = selections ?? [];

  String name;
  String code;
  final List<SelectionDraft> selections;

  /// Kept as it was: only the file can change it.
  final Map<String, List<String>> boardCode;
}

class SelectionDraft {
  SelectionDraft({
    this.name = '',
    this.token = '',
    this.choice = false,
    this.pins = '',
    this.choices = '',
    this.range = '0:255',
    this.value = '',
    this.boardItems = const {},
  });

  String name;

  /// What the value replaces in the code.
  String token;

  /// Picked from a list, and not a typed number.
  bool choice;

  /// The board's group of pins to offer, or empty.
  String pins;

  /// One `value: note` to a line, when not pins.
  String choices;

  /// `lowest:highest` of a number.
  String range;
  String value;
  final Map<String, List<(String, String)>> boardItems;
}
