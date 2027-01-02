import 'package:omni_wire/domain/entities/board.dart';
import 'package:omni_wire/domain/entities/result.dart';
import 'package:omni_wire/domain/entities/tool.dart';

abstract class ToolchainService {
  /// Where the tools are.
  String get folder;

  /// Uses [folder] from now on, or the default one when null.
  Result<bool> setFolder(String? folder);

  /// The installed version of each tool, null when it is not installed.
  Map<Tool, String?> installed();

  /// Whether the board files and packages were fetched too.
  bool get complete;

  /// Downloads what [board] is compiled with.
  Future<Result<bool>> installCore(
    Board board, {
    required void Function(String line) onLog,
  });

  /// Whether an Android app can be built.
  bool get androidReady;

  /// Downloads Java and Google's Android SDK. Only call it once the user has
  /// accepted Google's licence.
  Future<Result<bool>> installAndroid({
    required void Function(String line) onLog,
  });

  /// Installs what is missing and updates what is old.
  Future<Result<bool>> update({required void Function(String line) onLog});
}
