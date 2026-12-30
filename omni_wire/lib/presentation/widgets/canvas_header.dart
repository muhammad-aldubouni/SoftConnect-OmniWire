import "package:omni_wire/core/services_registeration.dart";
import "package:omni_wire/core/themeing/themes.dart";
import "package:omni_wire/presentation/viewmodels/ide_shell_viewmodel.dart";
import "package:omni_wire/presentation/widgets/project_widget.dart";
import "package:state_shell/material.dart";
import "package:google_fonts/google_fonts.dart";
import "package:state_shell/state_shell.dart";

Widget buildCanvasHeader(BuildContext context, IdeShellViewmodel vm) {
  final isDark = EnterpriseColors.isDark;
  return Container(
    height: 52,
    decoration: BoxDecoration(
      borderRadius: BorderRadius.circular(EnterpriseColors.radius),
      color: EnterpriseColors.surface,
      border: Border.all(color: EnterpriseColors.border),
    ),
    padding: const EdgeInsets.symmetric(horizontal: 12),
    child: Row(
      children: [
        Icon(Icons.hub, size: 20, color: EnterpriseColors.selected),
        const SizedBox(width: 8),
        Text(
          'OmniWire',
          style: GoogleFonts.jetBrainsMono(
            fontSize: 14,
            fontWeight: FontWeight.bold,
            color: EnterpriseColors.textBright,
          ),
        ),
        const SizedBox(width: 20),
        Expanded(
          child: SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Observer(
              notifier: vm.tabsState,
              builder: () => Row(
                spacing: 4,
                children: [
                  _tab(
                    'Controller Behavior',
                    Icons.account_tree,
                    vm.tabsState.data[0],
                    vm.viewEmbeddedCodeBuilder,
                  ),
                  _tab(
                    'App Builder',
                    Icons.phone_android,
                    vm.tabsState.data[1],
                    vm.viewAppBuilder,
                  ),
                  _tab(
                    'Broker',
                    Icons.dns_outlined,
                    vm.tabsState.data[4],
                    vm.viewBroker,
                  ),
                  _tab(
                    'Connection',
                    Icons.wifi,
                    vm.tabsState.data[2],
                    vm.viewConnection,
                  ),
                  _tab(
                    'Firmware',
                    Icons.memory,
                    vm.tabsState.data[3],
                    vm.viewFirmware,
                  ),
                ],
              ),
            ),
          ),
        ),
        IconButton(
          tooltip: isDark ? 'Switch to light theme' : 'Switch to dark theme',
          color: EnterpriseColors.textMuted,
          icon: Icon(
            isDark ? Icons.light_mode_outlined : Icons.dark_mode_outlined,
          ),
          // Not App.toggleTheme: from system mode it always picks light.
          onPressed: () {
            final app = serviceContainer.get<App>();
            isDark ? app.useLightTheme() : app.useDarkTheme();
          },
        ),
        const SizedBox(width: 8),
        ProjectWidget(vm: vm),
      ],
    ),
  );
}

Widget _tab(String label, IconData icon, bool active, VoidCallback onTap) {
  final color = active ? Colors.white : EnterpriseColors.textMuted;
  return Material(
    color: active ? EnterpriseColors.selected : Colors.transparent,
    borderRadius: BorderRadius.circular(EnterpriseColors.radius),
    child: InkWell(
      borderRadius: BorderRadius.circular(EnterpriseColors.radius),
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
        child: Row(
          spacing: 6,
          children: [
            Icon(icon, size: 16, color: color),
            Text(
              label,
              style: GoogleFonts.jetBrainsMono(
                fontSize: 12,
                color: color,
                fontWeight: FontWeight.w700,
              ),
            ),
          ],
        ),
      ),
    ),
  );
}
