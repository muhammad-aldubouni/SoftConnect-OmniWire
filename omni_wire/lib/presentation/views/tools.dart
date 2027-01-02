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

/// Installs the Android tools, once Google's licence is accepted.
Future<void> installAndroidTools(BuildContext context) async {
  final vm = serviceContainer.get<ToolchainViewmodel>();
  final accepted =
      vm.androidReady ||
      await showDialog<bool>(
            context: context,
            builder: (context) => AlertDialog(
              title: const Text('Android SDK licence'),
              content: const SelectableText(
                'Android apps are built with Google\'s Android SDK, which '
                'has its own licence. Read it at\n\n'
                'https://developer.android.com/studio/terms\n\n'
                'By pressing Accept you agree to it.',
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.pop(context, false),
                  child: const Text('Cancel'),
                ),
                FilledButton(
                  onPressed: () => Navigator.pop(context, true),
                  child: const Text('Accept and install'),
                ),
              ],
            ),
          ) ==
          true;
  if (!accepted) return;
  final result = await vm.installAndroid();
  final notices = serviceContainer.get<NotificationsViewmodel>();
  result.error
      ? notices.error(result.errorMessage)
      : notices.success('The Android tools are installed.');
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
            FormCard(icon: Icons.android, 'Android', [
              formNote(
                'Only needed to export Android apps: Java and Google\'s '
                'Android SDK. The first build downloads a few gigabytes more.',
              ),
              _row(
                'Android tools',
                vm.androidReady ? 'Installed' : 'Not installed',
              ),
              Align(
                alignment: Alignment.centerLeft,
                child: OutlinedButton.icon(
                  onPressed: vm.busy || !vm.ready
                      ? null
                      : () => installAndroidTools(context),
                  icon: const Icon(Icons.download, size: 16),
                  label: Text(
                    vm.androidReady ? 'Check for updates' : 'Install',
                  ),
                ),
              ),
              if (!vm.ready) formNote('Install the tools above first.'),
            ]),
          ],
        );
      },
    );
  }
}
