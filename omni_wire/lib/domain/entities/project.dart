import 'package:omni_wire/domain/entities/board.dart';
import 'package:omni_wire/domain/entities/code_block.dart';
import 'package:omni_wire/domain/entities/component.dart';
import 'package:omni_wire/domain/entities/room.dart';
import 'package:omni_wire/domain/entities/workflow.dart';

class Project {
  final String name;
  final String path;

  /// Replaced when its file is changed.
  Board board;
  final List<Component> components;
  final List<Workflow> workflows;
  final List<CodeBlock> controls;

  /// The rooms of the project's app.
  final List<Room> sections;

  Project({
    required this.name,
    required this.path,
    required this.board,
    required this.components,
    required this.workflows,
    required this.controls,
    required this.sections,
    this.appearance,
  });

  /// The app's title, top card and layout; null until they can be edited.
  CodeBlock? appearance;

  Project copyWith({
    required String name,
    required String path,
    required List<Component> components,
    required List<Workflow> workflows,
    Board? board,
  }) {
    return Project(
      name: name,
      path: path,
      board: board ?? this.board,
      components: components,
      workflows: workflows,
      controls: controls,
      sections: sections,
      appearance: appearance,
    );
  }
}
