import 'package:omni_wire/domain/entities/project.dart';
import 'package:omni_wire/domain/entities/result.dart';

abstract interface class FirmwareService {
  /// Serial ports a board may be plugged into.
  Future<Result<List<String>>> ports();

  /// Writes the sketch into [projectDirectory] and compiles it.
  /// With a [port] it also uploads. [connectionHeader] is needed when the
  /// sketch goes online.
  Future<Result<bool>> build(
    Project project,
    String projectDirectory, {
    String? port,
    String? connectionHeader,
    required void Function(String line) onLog,
  });
}
