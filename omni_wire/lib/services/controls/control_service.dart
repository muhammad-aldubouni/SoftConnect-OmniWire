import 'package:omni_wire/domain/entities/control_definition.dart';
import 'package:omni_wire/domain/entities/result.dart';

/// Makes and edits kinds of control. One is written in a workshop app of its
/// own, and reaches the template only when it passes the check.
abstract interface class ControlService {
  /// Makes the workshop app ready and gives its folder.
  Future<Result<String>> prepare();

  Result<List<ControlInfo>> list();

  /// A new control, as a copy of [base]. Gives its folder name.
  Result<String> create(String title, String base);

  /// A built-in one is read from the template; another is opened as a draft.
  Result<ControlDefinition> load(String name);

  Result<bool> save(ControlDefinition control);

  /// Makes the workshop's preview show [name] with its default settings.
  Result<bool> preview(String name);

  /// What stops the control from working; empty when nothing does. Checks its
  /// settings and Dart code, and compiles its triggers for the board.
  Future<Result<List<String>>> check(String name);

  /// Puts a checked control in the template, for projects to copy.
  Future<Result<List<String>>> publish(String name);

  /// Where the control's code is.
  String codeFile(String name);
}
