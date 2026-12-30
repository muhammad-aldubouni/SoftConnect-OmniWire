import "package:omni_wire/core/themeing/themes.dart";
import "package:omni_wire/presentation/widgets/resizeable_container.dart";
import "package:state_shell/material.dart";
import "package:google_fonts/google_fonts.dart";

Widget buildRightSidebar(
  BuildContext context, {
  String title = 'Action Panel',
  Widget? child,
}) {
  return Padding(
    padding: const EdgeInsets.all(10),
    child: ResizableContainer(
      decoration: BoxDecoration(
        color: EnterpriseColors.surface,
        border: Border.all(style: .solid, color: EnterpriseColors.border),
        borderRadius: BorderRadius.circular(EnterpriseColors.radius),
      ),
      child: SizedBox(
        child: Column(
          children: [
            // Inspector Title Header
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: EnterpriseColors.surface,
                borderRadius: BorderRadius.circular(EnterpriseColors.radius),
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.start,
                children: [
                  Icon(
                    Icons.tune,
                    size: 16,
                    color: EnterpriseColors.textBright,
                  ),
                  const SizedBox(width: 6),
                  Text(
                    title,
                    style: GoogleFonts.jetBrainsMono(
                      fontSize: 14,
                      color: EnterpriseColors.textBright,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ],
              ),
            ),

            // Inspector Property Form Body
            Expanded(
              child: Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: EnterpriseColors.bg,
                  borderRadius: BorderRadius.circular(EnterpriseColors.radius),
                ),
                child: child,
              ),
            ),

            Divider(height: 1, color: EnterpriseColors.border),
          ],
        ),
      ),
    ),
  );
}
