import 'package:omni_wire/core/services_registeration.dart';
import 'package:omni_wire/presentation/viewmodels/designer_viewmodel.dart';
import 'package:omni_wire/presentation/viewmodels/embedded_code_builder_viewmodel.dart';
import 'package:omni_wire/presentation/widgets/empty_state.dart';
import 'package:omni_wire/presentation/widgets/form_card.dart';
import 'package:omni_wire/presentation/widgets/glass.dart';
import 'package:state_shell/material.dart';

/// Brings the open project's copies up to the library's.
class Updates extends StatefulWidget {
  const Updates({super.key});

  @override
  State<Updates> createState() => _UpdatesState();
}

class _UpdatesState extends State<Updates> {
  final EmbeddedCodeBuilderViewmodel parts = serviceContainer.get();
  final DesignerViewmodel app = serviceContainer.get();

  @override
  void initState() {
    super.initState();
    // After this frame: it notifies. A file may have been edited by hand.
    WidgetsBinding.instance.addPostFrameCallback((_) => parts.reload());
  }

  @override
  Widget build(BuildContext context) {
    Theme.of(context);
    return ListenableBuilder(
      listenable: Listenable.merge([parts, app]),
      builder: (context, _) {
        final project = parts.project;
        if (project == null) {
          return const GlassPanel(
            child: EmptyState(
              icon: Icons.folder_open,
              title: 'No project open',
              hint: 'Open the project to update.',
            ),
          );
        }
        return ListView(
          children: [
            FormCard(
              icon: Icons.developer_board,
              'Components of ${project.name}',
              [
                formNote(
                  'A project keeps its own copies. An update keeps the pins, '
                  'values and workflows.',
                ),
                if (parts.loadError.isNotEmpty) formNote(parts.loadError),
                if (parts.updates.isEmpty) const Text('Up to date.'),
                for (final update in parts.updates)
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    title: Text(update.old.componentName),
                    subtitle: Text(
                      update.problem ?? 'The library has changed it.',
                    ),
                    trailing: OutlinedButton(
                      onPressed: update.problem == null
                          ? () => parts.updateComponent(update)
                          : null,
                      child: const Text('Update'),
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 12),
            FormCard(icon: Icons.widgets_outlined, 'Controls of its app', [
              if (!app.hasApp)
                formNote(
                  'This project has no app yet. Open App Builder to make it.',
                )
              else
                Align(
                  alignment: Alignment.centerLeft,
                  child: OutlinedButton(
                    onPressed: app.updateControls,
                    child: const Text('Update Controls'),
                  ),
                ),
              if (app.message.isNotEmpty) formNote(app.message),
              if (app.note.isNotEmpty) Text(app.note),
            ]),
          ],
        );
      },
    );
  }
}
