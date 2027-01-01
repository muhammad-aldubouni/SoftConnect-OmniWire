import 'package:google_fonts/google_fonts.dart';
import 'package:omni_wire/core/services_registeration.dart';
import 'package:omni_wire/core/themeing/themes.dart';
import 'package:omni_wire/domain/entities/result.dart';
import 'package:omni_wire/domain/entities/tool.dart';
import 'package:omni_wire/presentation/viewmodels/notifications_viewmodel.dart';
import 'package:omni_wire/presentation/viewmodels/toolchain_viewmodel.dart';
import 'package:omni_wire/presentation/views/connection.dart';
import 'package:omni_wire/presentation/widgets/form_card.dart';
import 'package:state_shell/material.dart';

/// Installs or updates the tools and says how it went.
Future<void> updateTools() async {
  final result = await serviceContainer.get<ToolchainViewmodel>().update();
  final notices = serviceContainer.get<NotificationsViewmodel>();
  result.error
      ? notices.error(result.errorMessage)
      : notices.success('The tools are up to date.');
}

/// The programs the IDE builds with.
class Tools extends StatelessWidget {
  const Tools({super.key});

  void _report(Result<bool> result) {
    if (result.error) {
      serviceContainer.get<NotificationsViewmodel>().error(result.errorMessage);
    }
  }

  Widget _row(String name, String state) => Row(
    children: [
      Expanded(
        child: Text(name, style: TextStyle(color: EnterpriseColors.textBright)),
      ),
      formNote(state),
    ],
  );

  @override
  Widget build(BuildContext context) {
    Theme.of(context); // repaint when the theme changes
    final vm = serviceContainer.get<ToolchainViewmodel>();
    return ListenableBuilder(
      listenable: vm,
      builder: (context, _) {
        final installed = vm.installed;
        final missing = !vm.ready;
        return SettingsPage(
          children: [
            FormCard(icon: Icons.build_outlined, 'OmniWire\'s own tools', [
              formNote(
                'OmniWire uses only its own copies, kept in this folder. '
                'A first install downloads several gigabytes. Changing the '
                'folder moves nothing.',
              ),
              SelectableText(
                vm.folder,
                style: TextStyle(color: EnterpriseColors.textBright),
              ),
              Wrap(
                spacing: 8,
                children: [
                  OutlinedButton.icon(
                    onPressed: vm.busy
                        ? null
                        : () async => _report(await vm.chooseFolder()),
                    icon: const Icon(Icons.folder_open, size: 16),
                    label: const Text('Change folder'),
                  ),
                  TextButton(
                    onPressed: vm.busy
                        ? null
                        : () => _report(vm.setFolder(null)),
                    child: const Text('Use default'),
                  ),
                ],
              ),
              for (final tool in Tool.values)
                _row(tool.label, installed[tool] ?? 'Not installed'),
              _row(
                'Board files and packages',
                vm.complete ? 'Installed' : 'Not complete',
              ),
              Align(
                alignment: Alignment.centerLeft,
                child: FilledButton.icon(
                  onPressed: vm.busy ? null : updateTools,
                  icon: const Icon(Icons.download, size: 16),
                  label: Text(
                    vm.busy
                        ? 'Working…'
                        : missing
                        ? 'Install'
                        : 'Check for updates',
                  ),
                ),
              ),
              if (vm.busy) const LinearProgressIndicator(),
              if (vm.log.isNotEmpty)
                Text(
                  vm.log.join('\n'),
                  style: GoogleFonts.jetBrainsMono(
                    color: EnterpriseColors.textMuted,
                    fontSize: 12,
                  ),
                ),
            ]),
          ],
        );
      },
    );
  }
}
