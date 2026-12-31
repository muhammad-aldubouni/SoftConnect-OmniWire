import 'package:state_shell/material.dart';
import 'package:omni_wire/core/enums/logical_operation.dart';
import 'package:omni_wire/core/themeing/themes.dart';
import 'package:omni_wire/presentation/widgets/button.dart';
import 'package:google_fonts/google_fonts.dart';

class ConditionGroupView extends StatelessWidget {
  final List<Widget> childs;
  final Widget addCondition;
  final VoidCallback onAddGroup;
  final VoidCallback onToggle;
  final LogicalOperation operation;

  /// Null for the root group, which cannot be removed.
  final VoidCallback? onRemove;
  const ConditionGroupView({
    super.key,
    required this.addCondition,
    required this.onAddGroup,
    required this.onToggle,
    required this.onRemove,
    required this.operation,
    required this.childs,
  });

  @override
  Widget build(BuildContext context) {
    final and = operation == .and;
    final color = and ? EnterpriseColors.andLine : EnterpriseColors.orLine;
    final fill = and ? EnterpriseColors.selected : EnterpriseColors.operatorOr;
    return Container(
      decoration: BoxDecoration(
        border: BoxBorder.all(width: 1.5, color: color),
        borderRadius: BorderRadius.circular(EnterpriseColors.cardRadius),
      ),
      padding: const EdgeInsets.all(10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: 10,
        children: [
          Wrap(
            spacing: 10,
            runSpacing: 8,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              ElevatedButton(
                style: ButtonStyle(
                  backgroundColor: WidgetStatePropertyAll(fill),
                ),
                onPressed: onToggle,
                child: Text(
                  operation == .and ? "AND" : "OR",
                  style: GoogleFonts.jetBrainsMono(
                    color: and ? EnterpriseColors.onSelected : Colors.white,
                    fontWeight: .w700,
                  ),
                ),
              ),
              addCondition,
              Button(label: 'Add Group', onPressed: onAddGroup),
              if (onRemove != null)
                IconButton(
                  tooltip: 'Remove group',
                  onPressed: onRemove,
                  icon: const Icon(Icons.close),
                  color: EnterpriseColors.textBright,
                ),
            ],
          ),
          ...childs,
        ],
      ),
    );
  }
}
