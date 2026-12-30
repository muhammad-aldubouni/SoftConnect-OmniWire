import 'package:omni_wire/core/themeing/themes.dart';
import 'package:state_shell/material.dart';

/// What to show where there is nothing yet.
class EmptyState extends StatelessWidget {
  const EmptyState({
    super.key,
    required this.icon,
    required this.title,
    this.hint,
    this.actions = const [],
  });

  final IconData icon;
  final String title;
  final String? hint;
  final List<Widget> actions;

  @override
  Widget build(BuildContext context) {
    Theme.of(context); // repaint when the theme changes
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          spacing: 10,
          children: [
            Icon(icon, size: 40, color: EnterpriseColors.textMuted),
            Text(
              title,
              textAlign: TextAlign.center,
              style: TextStyle(
                color: EnterpriseColors.textBright,
                fontWeight: FontWeight.w600,
                fontSize: 15,
              ),
            ),
            if (hint != null)
              Text(
                hint!,
                textAlign: TextAlign.center,
                style: TextStyle(color: EnterpriseColors.textMuted),
              ),
            if (actions.isNotEmpty)
              Wrap(spacing: 10, runSpacing: 8, children: actions),
          ],
        ),
      ),
    );
  }
}
