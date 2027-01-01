import 'package:omni_wire/domain/entities/board.dart';
import 'package:omni_wire/domain/entities/result.dart';

abstract interface class BoardsService {
  /// Every board that can be read, in the order lists show them.
  List<Board> get all;

  /// The files that could not be read, and why, by the board's id.
  Map<String, String> get broken;

  /// Reads the folder again.
  void reload();

  /// Throws when no readable file describes [name].
  Board byName(String name);

  /// Whether the board came with the IDE, and so is only looked at.
  bool builtIn(String name);

  /// Writes a board made in the IDE. Refuses a built-in one.
  Result<bool> save(Board board);
}
