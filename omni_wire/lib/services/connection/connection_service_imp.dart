import 'dart:convert';
import 'dart:io';

import 'package:omni_wire/domain/entities/connection_settings.dart';
import 'package:omni_wire/domain/entities/result.dart';
import 'package:omni_wire/domain/models/connection_settings_model.dart';
import 'package:omni_wire/services/connection/connection_service.dart';

class ConnectionServiceImp implements ConnectionService {
  File _file(String directory) => File('$directory/connection.json');

  @override
  Result<ConnectionSettings> load(String projectDirectory) {
    try {
      final file = _file(projectDirectory);
      if (!file.existsSync()) {
        return const Result(ConnectionSettings(), false, '');
      }
      final json = jsonDecode(file.readAsStringSync()) as Map<String, dynamic>;
      return Result(ConnectionSettingsModel.fromJson(json), false, '');
    } catch (error) {
      return Result(null, true, 'Could not read the connection: $error');
    }
  }

  @override
  Result<bool> save(String projectDirectory, ConnectionSettings settings) {
    try {
      final file = _file(projectDirectory);
      if (!file.existsSync()) file.createSync();
      // Only its owner may read the passwords.
      if (!Platform.isWindows) Process.runSync('chmod', ['600', file.path]);
      file.writeAsStringSync(
        jsonEncode(ConnectionSettingsModel.toJson(settings)),
      );
      return const Result(true, false, '');
    } catch (error) {
      return Result(false, true, 'Could not save the connection: $error');
    }
  }
}
