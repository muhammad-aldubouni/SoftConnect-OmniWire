/// The part of the board's connection code that differs between chips,
/// described by a file in `connections/`. Every list is lines of C++.
class WifiFamily {
  const WifiFamily({
    required this.name,
    required this.label,
    this.includes = const [],
    this.secureClient = const [],
    this.plainClient = const [],
    this.start = const [],
    this.secureSetup = const [],
    this.boardId = '',
    this.beforeConnect = const [],
  });

  /// The file's name, which a board's `wifi` refers to.
  final String name;
  final String label;
  final List<String> includes;

  /// Declares `omniNet` for an encrypted connection.
  final List<String> secureClient;

  /// Declares `omniNet` otherwise.
  final List<String> plainClient;

  /// Run in `setup` to join the Wi-Fi.
  final List<String> start;

  /// Run in `setup` for an encrypted connection.
  final List<String> secureSetup;

  /// A `String` that tells this board from another.
  final String boardId;

  /// Run on every loop before connecting, with or without Wi-Fi. It may
  /// `return` to try again on the next one, and must not wait.
  final List<String> beforeConnect;
}
