import 'package:omni_wire/domain/entities/export_settings.dart';
import 'package:omni_wire/domain/entities/result.dart';

/// Packs a project's broker for a Linux server.
abstract class ExportService {
  Result<ExportSettings> load(String projectDirectory);

  Result<bool> save(String projectDirectory, ExportSettings settings);

  /// Writes a zip into [folder] and returns its path.
  Future<Result<String>> exportZip(
    String projectDirectory,
    ExportSettings settings,
    String folder,
  );
}
