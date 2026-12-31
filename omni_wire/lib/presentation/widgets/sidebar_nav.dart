import 'package:omni_wire/core/themeing/themes.dart';
import 'package:state_shell/material.dart';

/// One entry of a side navigation.
class NavItem extends StatelessWidget {
  const NavItem(this.label, this.icon, this.active, this.onTap, {super.key});

  final String label;
  final IconData icon;
  final bool active;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    Theme.of(context); // repaint when the theme changes
    final color = active
        ? EnterpriseColors.onSelected
        : EnterpriseColors.textBright;
    final radius = BorderRadius.circular(12);
    return Semantics(
      selected: active,
      button: true,
      child: Material(
        color: active ? EnterpriseColors.selected : Colors.transparent,
        borderRadius: radius,
        child: InkWell(
          borderRadius: radius,
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 11),
            child: Row(
              spacing: 10,
              children: [
                Icon(icon, size: 18, color: color),
                Expanded(
                  child: Text(
                    label,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: color,
                      fontWeight: FontWeight.w700,
                      fontSize: 13,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// A small heading over a group of entries.
Widget navHeading(String text) => Padding(
  padding: const EdgeInsets.fromLTRB(4, 8, 4, 2),
  child: Text(
    text.toUpperCase(),
    style: TextStyle(
      color: EnterpriseColors.textMuted,
      fontWeight: FontWeight.w800,
      fontSize: 11,
      letterSpacing: 1,
    ),
  ),
);
