import 'package:omni_wire/domain/entities/project.dart';
import 'package:omni_wire/domain/entities/result.dart';

abstract interface class CodeGeneratorService {
  /// Builds the Arduino sketch for the project's board.
  Result<String> generate(Project project);
}
