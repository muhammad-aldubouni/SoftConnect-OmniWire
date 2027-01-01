import "package:omni_wire/core/services_registeration.dart";
import "package:omni_wire/core/themeing/themes.dart";
import "package:omni_wire/presentation/viewmodels/appearance_viewmodel.dart";
import "package:omni_wire/presentation/viewmodels/ide_shell_viewmodel.dart";
import "package:omni_wire/presentation/widgets/glass.dart";
import "package:omni_wire/presentation/widgets/project_widget.dart";
import "package:state_shell/material.dart";

/// The top bar. Its controls are on the right: a menu over the app preview,
/// which is drawn above Flutter, would be hidden.
Widget buildCanvasHeader(BuildContext context, IdeShellViewmodel vm) {
  final isDark = EnterpriseColors.isDark;
  return GlassPanel(
    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
    child: Row(
      mainAxisAlignment: MainAxisAlignment.end,
      spacing: 10,
      children: [
        IconButton(
          tooltip: isDark ? 'Switch to light theme' : 'Switch to dark theme',
          color: EnterpriseColors.textMuted,
          icon: Icon(
            isDark ? Icons.light_mode_outlined : Icons.dark_mode_outlined,
          ),
          // Not App.toggleTheme: from system mode it always picks light.
          onPressed: () => serviceContainer.get<AppearanceViewmodel>().setTheme(
            isDark ? ThemeMode.light : ThemeMode.dark,
          ),
        ),
        ProjectWidget(vm: vm),
      ],
    ),
  );
}
