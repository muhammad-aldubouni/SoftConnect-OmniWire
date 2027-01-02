import 'package:omni_wire/domain/entities/app_export_settings.dart';
import 'package:omni_wire/domain/entities/code_block.dart';
import 'package:omni_wire/domain/entities/result.dart';
import 'package:omni_wire/domain/entities/room.dart';

abstract interface class AppExportService {
  /// What was chosen for this project, or a first suggestion.
  Result<AppExportSettings> load(String projectDirectory);

  Result<bool> save(String projectDirectory, AppExportSettings settings);

  /// Why this computer cannot build for [target], or null when it can.
  String? unavailable(AppTarget target);

  /// Builds the project's app, without its login, into [folder] and gives the
  /// file written. The project's own app is not changed.
  Future<Result<String>> export(
    String projectDirectory,
    List<Room> rooms,
    CodeBlock? appearance,
    AppExportSettings settings,
    AppTarget target,
    String folder, {
    required void Function(String line) onLog,
  });
}
