import 'package:omni_wire/domain/entities/connection_settings.dart';
import 'package:omni_wire/domain/entities/project.dart';
import 'package:omni_wire/domain/entities/result.dart';

abstract interface class CodeGeneratorService {
  /// Builds the Arduino sketch for the project's board.
  /// A project whose workflows use the app's controls includes `connection.h`.
  Result<String> generate(Project project);

  /// Whether the board has to be online for this project.
  bool usesApp(Project project);

  /// `connection.h`: where to connect, and the app's [device] name for topics.
  Result<String> connectionHeader(ConnectionSettings settings, String device);
}
