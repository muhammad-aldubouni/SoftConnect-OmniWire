import "package:omni_wire/core/themeing/themes.dart";
import "package:omni_wire/presentation/widgets/resizeable_container.dart";
import "package:state_shell/material.dart";
import "package:omni_wire/presentation/widgets/glass.dart";
import "package:omni_wire/presentation/widgets/sidebar_nav.dart";

Widget buildRightSidebar(
  BuildContext context, {
  String title = 'Action Panel',
  Widget? child,
}) {
  return Padding(
    padding: const EdgeInsets.only(left: 12),
    child: ResizableContainer(
      decoration: const BoxDecoration(),
      child: GlassPanel(
        padding: const EdgeInsets.fromLTRB(16, 14, 14, 14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: 12,
          children: [
            Row(
              spacing: 6,
              children: [
                Icon(Icons.tune, size: 16, color: EnterpriseColors.textMuted),
                Expanded(child: navHeading(title)),
              ],
            ),
            if (child != null) Expanded(child: child),
          ],
        ),
      ),
    ),
  );
}
