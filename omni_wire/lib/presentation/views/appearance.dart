import 'package:omni_wire/core/services_registeration.dart';
import 'package:omni_wire/presentation/viewmodels/appearance_viewmodel.dart';
import 'package:omni_wire/presentation/views/connection.dart';
import 'package:omni_wire/presentation/widgets/form_card.dart';
import 'package:state_shell/material.dart';

/// Settings of the IDE itself, not of the project.
class Appearance extends StatelessWidget {
  const Appearance({super.key});

  @override
  Widget build(BuildContext context) {
    Theme.of(context); // repaint when the theme changes
    final vm = serviceContainer.get<AppearanceViewmodel>();
    return ListenableBuilder(
      listenable: vm,
      builder: (context, _) => SettingsPage(
        children: [
          FormCard(
            icon: Icons.palette_outlined,
            'OmniWire only, not your app',
            [
              SegmentedButton<ThemeMode>(
                segments: const [
                  ButtonSegment(
                    value: ThemeMode.system,
                    icon: Icon(Icons.computer),
                    label: Text('Follow system'),
                  ),
                  ButtonSegment(
                    value: ThemeMode.light,
                    icon: Icon(Icons.light_mode_outlined),
                    label: Text('Light'),
                  ),
                  ButtonSegment(
                    value: ThemeMode.dark,
                    icon: Icon(Icons.dark_mode_outlined),
                    label: Text('Dark'),
                  ),
                ],
                selected: {vm.theme},
                onSelectionChanged: (chosen) => vm.setTheme(chosen.single),
              ),
              SwitchRow('Glass panels', vm.glassPanels, vm.setGlassPanels),
              SwitchRow('Animations', vm.animations, vm.setAnimations),
            ],
          ),
        ],
      ),
    );
  }
}
