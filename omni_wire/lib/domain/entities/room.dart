import 'package:omni_wire/domain/entities/code_block.dart';

/// A room of the project's app and the controls in it.
class Room {
  Room(this.name, [List<CodeBlock>? controls]) : controls = controls ?? [];

  String name;

  /// Each is a code block named `<type>_<number>`, which is also its id.
  final List<CodeBlock> controls;
}

/// `slider` for the control `slider_3`.
String controlType(CodeBlock control) =>
    control.name.substring(0, control.name.lastIndexOf('_'));
