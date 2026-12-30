import 'package:omni_wire/presentation/widgets/button.dart';
import 'package:state_shell/material.dart';

/// An "Add ..." button that opens a list to pick from.
class BlockMenu<T> extends StatelessWidget {
  const BlockMenu({
    super.key,
    required this.label,
    required this.items,
    required this.nameOf,
    required this.onSelected,
  });

  final String label;
  final List<T> items;
  final String Function(T item) nameOf;
  final void Function(T item) onSelected;

  @override
  Widget build(BuildContext context) {
    return MenuAnchor(
      menuChildren: [
        if (items.isEmpty)
          const MenuItemButton(child: Text('Add a component first')),
        for (final item in items)
          MenuItemButton(
            onPressed: () => onSelected(item),
            child: Text(nameOf(item)),
          ),
      ],
      builder: (context, controller, _) => Button(
        label: label,
        onPressed: () =>
            controller.isOpen ? controller.close() : controller.open(),
      ),
    );
  }
}
