import 'package:omni_wire/domain/entities/connection_settings.dart';
import 'package:omni_wire/domain/entities/result.dart';

/// Keeps a project's connection settings, apart from the project file because
/// they hold passwords.
abstract interface class ConnectionService {
  Result<ConnectionSettings> load(String projectDirectory);
  Result<bool> save(String projectDirectory, ConnectionSettings settings);
}
