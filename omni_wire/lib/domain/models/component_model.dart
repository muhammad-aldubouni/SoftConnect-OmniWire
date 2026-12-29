import 'package:omni_wire/core/enums/board.dart';
import 'package:omni_wire/domain/models/code_block_model.dart';
import 'package:omni_wire/domain/entities/component.dart';

class ComponentModel {
  final String componentName;
  final Map<Board, BoardSupport> boards;
  final List<CodeBlockModel> globals;
  final CodeBlockModel setup;
  final List<CodeBlockModel> actions;
  final List<CodeBlockModel> triggers;

  ComponentModel({
    required this.componentName,
    required this.boards,
    required this.globals,
    required this.setup,
    required this.actions,
    required this.triggers,
  });

  static ComponentModel fromJson(Map<String, dynamic> json) => ComponentModel(
    componentName: json['component_name'] as String,
    boards: (json['boards'] as Map<String, dynamic>).map(
      (board, support) =>
          MapEntry(Board.values.byName(board), _supportFromJson(support)),
    ),
    globals:
        (json['globals'] as List<dynamic>?)
            ?.map(
              (item) => CodeBlockModel.fromJson(item as Map<String, dynamic>),
            )
            .toList() ??
        [],
    setup: CodeBlockModel.fromJson(
      json['setup'] as Map<String, dynamic>? ?? {},
    ),

    actions:
        (json['actions'] as List<dynamic>?)
            ?.map(
              (item) => CodeBlockModel.fromJson(item as Map<String, dynamic>),
            )
            .toList() ??
        [],
    triggers:
        (json['triggers'] as List<dynamic>?)
            ?.map(
              (item) => CodeBlockModel.fromJson(item as Map<String, dynamic>),
            )
            .toList() ??
        [],
  );

  static BoardSupport _supportFromJson(Object? json) {
    final map = json as Map<String, dynamic>;
    return (
      libraries: [
        for (final item in map['libraries'] as List? ?? const [])
          (name: item['name'] as String, url: item['url'] as String?),
      ],
      includes: List<String>.from(map['includes'] as List? ?? const []),
    );
  }

  Map<String, dynamic> toJson() => {
    'component_name': componentName,
    'boards': boards.map(
      (board, support) => MapEntry(board.name, {
        'libraries': [
          for (final library in support.libraries)
            {
              'name': library.name,
              if (library.url != null) 'url': library.url,
            },
        ],
        'includes': support.includes,
      }),
    ),
    'globals': globals,
    'setup': setup.toJson(),
    'actions': actions.map((block) => block.toJson()).toList(),
    'triggers': triggers.map((block) => block.toJson()).toList(),
  };

  Component toEntity() => Component(
    componentName: componentName,
    boards: boards,
    globals: globals.map((block) => block.toEntity()).toList(),
    setup: setup.toEntity(),
    actions: actions.map((block) => block.toEntity()).toList(),
    triggers: triggers.map((block) => block.toEntity()).toList(),
  );

  static ComponentModel fromEntity(Component component) => ComponentModel(
    componentName: component.componentName,
    boards: component.boards,
    globals: component.globals.map(CodeBlockModel.fromEntity).toList(),
    setup: CodeBlockModel.fromEntity(component.setup),
    actions: component.actions.map(CodeBlockModel.fromEntity).toList(),
    triggers: component.triggers.map(CodeBlockModel.fromEntity).toList(),
  );
}
