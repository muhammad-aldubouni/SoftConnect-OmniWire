import 'package:state_shell/material.dart';
import 'package:omni_wire/core/enums/board.dart';
import 'package:omni_wire/core/themeing/themes.dart';
import 'package:omni_wire/domain/entities/code_block.dart';
import 'package:omni_wire/domain/entities/selection.dart';
import 'package:google_fonts/google_fonts.dart';

/// A block's name with an input for each of its values.
class CodeBlockView extends StatelessWidget {
  final CodeBlock codeBlock;
  final Board board;
  final void Function(Selection selection, String value) onChanged;
  final VoidCallback onRemove;
  const CodeBlockView({
    super.key,
    required this.codeBlock,
    required this.board,
    required this.onChanged,
    required this.onRemove,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(10, 4, 4, 10),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(EnterpriseColors.radius),
        color: EnterpriseColors.panel,
        border: Border.all(color: EnterpriseColors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.data_object, color: EnterpriseColors.green),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  codeBlock.name,
                  style: GoogleFonts.jetBrainsMono(
                    color: EnterpriseColors.textBright,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              IconButton(
                tooltip: 'Remove',
                onPressed: onRemove,
                icon: Icon(
                  Icons.close,
                  size: 18,
                  color: EnterpriseColors.textBright,
                ),
              ),
            ],
          ),
          for (final selection in codeBlock.selections)
            Padding(
              padding: const EdgeInsets.fromLTRB(0, 8, 6, 0),
              child: _input(selection),
            ),
        ],
      ),
    );
  }

  Widget _input(Selection selection) {
    final style = GoogleFonts.jetBrainsMono(
      color: EnterpriseColors.equalColor,
      fontSize: 12,
    );
    final isChoice = selection.range == 'selection';
    final decoration = InputDecoration(
      isDense: true,
      labelText: isChoice || selection.range == null
          ? selection.name
          : '${selection.name} (${selection.range?.replaceFirst(':', ' to ')})',
      labelStyle: TextStyle(color: EnterpriseColors.paramColor),
      border: const OutlineInputBorder(),
    );
    if (!isChoice) {
      return TextFormField(
        key: ObjectKey(selection),
        initialValue: selection.value,
        style: style,
        decoration: decoration,
        onChanged: (value) => onChanged(selection, value),
      );
    }
    final items = selection.itemsFor(board) ?? const [];
    return DropdownButtonFormField<String>(
      key: ObjectKey(selection),
      // A value from another board is not in the list.
      initialValue: items.any((item) => item.$1 == selection.value)
          ? selection.value
          : null,
      isExpanded: true,
      style: style,
      dropdownColor: EnterpriseColors.surface,
      decoration: decoration,
      items: [
        for (final (value, note) in items)
          DropdownMenuItem(
            value: value,
            child: Text('$value  ($note)', overflow: TextOverflow.ellipsis),
          ),
      ],
      onChanged: (value) => onChanged(selection, value ?? ''),
    );
  }
}
