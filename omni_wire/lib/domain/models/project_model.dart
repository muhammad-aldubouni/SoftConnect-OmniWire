import 'package:omni_wire/domain/entities/board.dart';
import 'package:omni_wire/services/boards/boards_service_imp.dart';
import 'package:omni_wire/domain/models/code_block_model.dart';
import 'package:omni_wire/domain/models/component_model.dart';
import 'package:omni_wire/domain/models/room_model.dart';
import 'package:omni_wire/domain/models/workflow_model.dart';
import 'package:omni_wire/domain/entities/project.dart';

class ProjectModel {
  final String name;
  final String path;
  final Board board;
  final List<ComponentModel> components;
  final List<WorkflowModel> workflows;
  final List<CodeBlockModel> controls;
  final List<RoomModel> sections;

  ProjectModel({
    required this.name,
    required this.path,
    required this.board,
    required this.components,
    required this.workflows,
    required this.controls,
    required this.sections,
    this.appearance,
  });

  final CodeBlockModel? appearance;

  static ProjectModel fromJson(Map<String, dynamic> json) => ProjectModel(
    name: json['name'] as String,
    path: json['path'] as String,
    // Projects saved before boards existed were ESP32 only.
    board: BoardsServiceImp.instance.byName(
      json['board'] as String? ?? 'esp32',
    ),
    components:
        (json['components'] as List<dynamic>?)
            ?.map(
              (item) => ComponentModel.fromJson(item as Map<String, dynamic>),
            )
            .toList() ??
        [],
    workflows:
        (json['workflows'] as List<dynamic>?)
            ?.map(
              (item) => WorkflowModel.fromJson(item as Map<String, dynamic>),
            )
            .toList() ??
        [],
    controls:
        (json['controls'] as List<dynamic>?)
            ?.map(
              (item) => CodeBlockModel.fromJson(item as Map<String, dynamic>),
            )
            .toList() ??
        [],
    appearance: json['appearance'] == null
        ? null
        : CodeBlockModel.fromJson(json['appearance'] as Map<String, dynamic>),
    sections: [
      for (final (index, room)
          in (json['sections'] as List<dynamic>? ?? []).indexed)
        RoomModel.fromJson(room, index + 1),
    ],
  );

  static ProjectModel fromEntity(Project project) => ProjectModel(
    name: project.name,
    path: project.path,
    board: project.board,
    components: project.components
        .map((component) => ComponentModel.fromEntity(component))
        .toList(),
    workflows: project.workflows
        .map((workflow) => WorkflowModel.fromEntity(workflow))
        .toList(),
    controls: project.controls
        .map((control) => CodeBlockModel.fromEntity(control))
        .toList(),
    sections: project.sections.map(RoomModel.fromEntity).toList(),
    appearance: project.appearance == null
        ? null
        : CodeBlockModel.fromEntity(project.appearance!),
  );

  Map<String, dynamic> toJson() => {
    'name': name,
    'path': path,
    'board': board.name,
    'components': components.map((component) => component.toJson()).toList(),
    'workflows': workflows.map((workflow) => workflow.toJson()).toList(),
    'controls': controls.map((control) => control.toJson()).toList(),
    'sections': sections.map((room) => room.toJson()).toList(),
    if (appearance != null) 'appearance': appearance!.toJson(),
  };

  Project toEntity() => Project(
    name: name,
    path: path,
    board: board,
    components: components.map((component) => component.toEntity()).toList(),
    workflows: workflows.map((workflow) => workflow.toEntity()).toList(),
    controls: controls.map((control) => control.toEntity()).toList(),
    sections: sections.map((room) => room.toEntity()).toList(),
    appearance: appearance?.toEntity(),
  );
}
