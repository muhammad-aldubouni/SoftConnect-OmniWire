import 'package:omni_wire/core/enums/board.dart';
import 'package:omni_wire/domain/entities/code_block.dart';

/// A library to install. [url] is null when the board's toolchain ships it.
typedef Library = ({String name, String? url});

/// What a component needs installed and included on one board.
typedef BoardSupport = ({List<Library> libraries, List<String> includes});

class Component {
  final String componentName;
  /// The boards this component works on.
  final Map<Board, BoardSupport> boards;
  final List<CodeBlock> globals;
  final CodeBlock setup;
  final List<CodeBlock> actions;
  final List<CodeBlock> triggers;

  Component({
    required this.componentName,
    required this.boards,
    required this.globals,
    required this.setup,
    required this.actions,
    required this.triggers,
  });

  Component getCopy(String id) => Component(
    componentName: componentName.replaceAll('<id>', id),
    boards: boards,
    globals: globals.map((block) => block.getCopy(id)).toList(),
    setup: setup.getCopy(id),
    actions: actions.map((block) => block.getCopy(id)).toList(),
    triggers: triggers.map((block) => block.getCopy(id)).toList(),
  );
}
