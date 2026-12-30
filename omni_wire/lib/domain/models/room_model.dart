import 'package:omni_wire/domain/entities/room.dart';
import 'package:omni_wire/domain/models/code_block_model.dart';

class RoomModel {
  RoomModel(this.name, this.controls);

  final String name;
  final List<CodeBlockModel> controls;

  /// [position] names rooms saved before they had names: a bare list of blocks.
  static RoomModel fromJson(Object? json, int position) {
    final (name, controls) = switch (json) {
      List<dynamic> blocks => ('Room $position', blocks),
      _ => (
        (json as Map<String, dynamic>)['name'] as String,
        json['controls'] as List<dynamic>,
      ),
    };
    return RoomModel(name, [
      for (final block in controls)
        CodeBlockModel.fromJson(block as Map<String, dynamic>),
    ]);
  }

  static RoomModel fromEntity(Room room) => RoomModel(room.name, [
    for (final block in room.controls) CodeBlockModel.fromEntity(block),
  ]);

  Map<String, dynamic> toJson() => {
    'name': name,
    'controls': [for (final block in controls) block.toJson()],
  };

  Room toEntity() =>
      Room(name, [for (final block in controls) block.toEntity()]);
}
