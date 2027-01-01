import 'dart:convert';
import 'dart:io';

import 'package:omni_wire/domain/entities/board.dart';
import 'package:omni_wire/domain/entities/result.dart';
import 'package:omni_wire/domain/models/board_model.dart';
import 'package:omni_wire/services/boards/boards_service.dart';

class BoardsServiceImp implements BoardsService {
  BoardsServiceImp({this.folder = '../boards'});

  /// Reading a project needs the boards, so this is shared like the toolchain.
  static final instance = BoardsServiceImp();

  static const _builtIn = ['esp32', 'arduinoUno'];

  /// Relative to where the IDE runs, as the app template is.
  String folder;

  List<Board>? _cache;
  String? _read;

  final _broken = <String, String>{};

  @override
  Map<String, String> get broken {
    all; // reads them
    return _broken;
  }

  @override
  void reload() => _cache = null;

  @override
  List<Board> get all {
    if (_cache != null && _read == folder) return _cache!;
    final boards = <Board>[];
    _broken.clear();
    for (final file in Directory(folder).listSync().whereType<File>()) {
      if (!file.path.endsWith('.json')) continue;
      final name = file.uri.pathSegments.last.replaceFirst('.json', '');
      try {
        boards.add(
          BoardModel.fromJson(
            name,
            jsonDecode(file.readAsStringSync()) as Map<String, dynamic>,
          ),
        );
      } catch (error) {
        // Skipped: one bad file must not stop every build.
        _broken[name] = 'Could not load ${file.path}: $error';
      }
    }
    boards.sort(
      (a, b) => a.order != b.order
          ? a.order.compareTo(b.order)
          : a.name.compareTo(b.name),
    );
    _read = folder;
    return _cache = boards;
  }

  @override
  Board byName(String name) => all.firstWhere(
    (board) => board.name == name,
    orElse: () => throw FormatException(
      _broken[name] ?? 'There is no board file for "$name" in $folder.',
    ),
  );

  @override
  bool builtIn(String name) => _builtIn.contains(name);

  @override
  Result<bool> save(Board board) {
    try {
      final problem = _problem(board);
      if (problem != null) return Result(false, true, problem);
      File('$folder/${board.name}.json').writeAsStringSync(
        '${const JsonEncoder.withIndent('\t').convert(BoardModel.toJson(board))}\n',
      );
      _cache = null;
      return const Result(true, false, '');
    } catch (error) {
      return Result(false, true, 'Could not save the board: $error');
    }
  }

  String? _problem(Board board) {
    if (!RegExp(r'^[a-zA-Z][a-zA-Z0-9]*$').hasMatch(board.name)) {
      return 'The file name takes letters and digits only, starting with a '
          'letter.';
    }
    if (builtIn(board.name)) return '${board.name} is built in.';
    if (board.label.trim().isEmpty) return 'Give the board a name.';
    final part = RegExp(r'^[\w.-]+$');
    final fqbn = board.fqbn.split(':');
    if (fqbn.length < 3 || !fqbn.take(3).every(part.hasMatch)) {
      return 'The compiler name looks like esp32:esp32:esp32s3.';
    }
    final url = board.indexUrl;
    // A comma would add a second address to what arduino-cli is given.
    if (url != null && (!url.startsWith('https://') || url.contains(','))) {
      return 'The index address must be one https:// address.';
    }
    return null;
  }
}
