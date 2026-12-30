import 'package:google_fonts/google_fonts.dart';
import 'package:omni_wire/core/enums/board.dart';
import 'package:omni_wire/core/themeing/themes.dart';
import 'package:omni_wire/domain/entities/code_block.dart';
import 'package:omni_wire/domain/entities/room.dart';
import 'package:omni_wire/presentation/viewmodels/designer_viewmodel.dart';
import 'package:omni_wire/presentation/widgets/block_menu.dart';
import 'package:omni_wire/presentation/widgets/button.dart';
import 'package:omni_wire/presentation/widgets/code_block_view.dart';
import 'package:omni_wire/presentation/widgets/empty_state.dart';
import 'package:state_shell/material.dart';

/// The app's rooms and the controls in each.
Widget roomsPanel(BuildContext context, DesignerViewmodel vm) {
  Theme.of(context); // repaint when the theme changes
  final types = vm.types;
  return ListView(
    children: [
      Align(
        alignment: Alignment.centerLeft,
        child: Button(label: 'Add Room', onPressed: vm.addRoom),
      ),
      if (vm.message.isNotEmpty) _problem(vm.message),
      if (vm.rooms.isEmpty)
        const Padding(
          padding: EdgeInsets.only(top: 40),
          child: EmptyState(
            icon: Icons.meeting_room_outlined,
            title: 'No rooms',
            hint: 'Add a room, then put controls in it.',
          ),
        ),
      for (final room in vm.rooms) _room(vm, room, types, key: ObjectKey(room)),
    ],
  );
}

/// The settings of the selected control.
Widget propertiesPanel(BuildContext context, DesignerViewmodel vm) {
  Theme.of(context); // repaint when the theme changes
  final control = vm.selected;
  if (control == null) {
    return const EmptyState(
      icon: Icons.touch_app_outlined,
      title: 'No control selected',
    );
  }
  final warning = vm.warning(control);
  final room = vm.rooms.firstWhere((room) => room.controls.contains(control));
  return ListView(
    children: [
      CodeBlockView(
        // Its fields keep their own text, so another control needs new ones.
        key: ObjectKey(control),
        codeBlock: control,
        board: Board.esp32, // no setting of a control depends on the board
        onChanged: vm.setValue,
        onRemove: () => vm.removeControl(room, control),
      ),
      if (warning != null) _problem(warning),
    ],
  );
}

Widget _problem(String text) => Padding(
  padding: const EdgeInsets.only(top: 8),
  child: Text(text, style: TextStyle(color: EnterpriseColors.danger)),
);

Widget _room(
  DesignerViewmodel vm,
  Room room,
  List<CodeBlock> types, {
  required Key key,
}) => Padding(
  key: key,
  padding: const EdgeInsets.only(top: 14),
  child: Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    spacing: 6,
    children: [
      Row(
        children: [
          Expanded(
            child: TextFormField(
              initialValue: room.name,
              style: GoogleFonts.jetBrainsMono(
                color: EnterpriseColors.textBright,
                fontWeight: FontWeight.bold,
              ),
              decoration: const InputDecoration(
                isDense: true,
                labelText: 'Room',
              ),
              onChanged: (name) => vm.renameRoom(room, name),
            ),
          ),
          IconButton(
            tooltip: 'Remove room',
            onPressed: () => vm.removeRoom(room),
            icon: Icon(
              Icons.delete_outline,
              size: 18,
              color: EnterpriseColors.textMuted,
            ),
          ),
        ],
      ),
      for (final control in room.controls) _control(vm, room, control),
      if (types.isEmpty)
        Text(
          'Controls appear once the app is ready.',
          style: TextStyle(color: EnterpriseColors.textMuted),
        )
      else
        BlockMenu<CodeBlock>(
          label: 'Add Control',
          items: types,
          nameOf: (type) => type.name,
          onSelected: (type) => vm.addControl(room, type),
        ),
    ],
  ),
);

Widget _control(DesignerViewmodel vm, Room room, CodeBlock control) {
  final isSelected = vm.selected == control;
  final label = control.selections
      .where((s) => s.replace == 'label')
      .firstOrNull
      ?.value;
  return Material(
    color: isSelected
        ? EnterpriseColors.selected.withAlpha(35)
        : EnterpriseColors.panel,
    shape: RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(EnterpriseColors.radius),
      side: BorderSide(
        color: isSelected ? EnterpriseColors.selected : EnterpriseColors.border,
      ),
    ),
    child: ListTile(
      dense: true,
      title: Text(
        label ?? control.name,
        overflow: TextOverflow.ellipsis,
        style: TextStyle(color: EnterpriseColors.textBright),
      ),
      // The name is the id: it is the topic's last part.
      subtitle: Text(
        control.name,
        style: TextStyle(color: EnterpriseColors.textMuted),
      ),
      trailing: IconButton(
        tooltip: 'Remove control',
        onPressed: () => vm.removeControl(room, control),
        icon: Icon(Icons.close, size: 16, color: EnterpriseColors.textMuted),
      ),
      onTap: () => vm.select(control),
    ),
  );
}
