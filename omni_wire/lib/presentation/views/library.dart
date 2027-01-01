import 'package:omni_wire/core/services_registeration.dart';
import 'package:omni_wire/presentation/viewmodels/ide_shell_viewmodel.dart';
import 'package:omni_wire/presentation/views/boards.dart';
import 'package:omni_wire/presentation/views/components.dart';
import 'package:omni_wire/presentation/views/controls.dart';
import 'package:omni_wire/presentation/views/updates.dart';
import 'package:omni_wire/presentation/views/wifi.dart';
import 'package:state_shell/material.dart';

/// Everything that adds to what the IDE can build.
class Library extends StatefulWidget {
  const Library({super.key});

  @override
  State<Library> createState() => _LibraryState();
}

class _LibraryState extends State<Library> {
  final IdeShellViewmodel shell = serviceContainer.get();

  @override
  Widget build(BuildContext context) {
    Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 12,
      children: [
        Align(
          alignment: Alignment.centerLeft,
          child: SegmentedButton<LibrarySection>(
            segments: [
              for (final section in LibrarySection.values)
                ButtonSegment(value: section, label: Text(section.label)),
            ],
            selected: {shell.librarySection},
            onSelectionChanged: (chosen) =>
                setState(() => shell.librarySection = chosen.single),
          ),
        ),
        // Only the open one: the controls' preview is drawn above Flutter.
        Expanded(
          child: switch (shell.librarySection) {
            LibrarySection.boards => const Boards(),
            LibrarySection.wifi => const Wifi(),
            LibrarySection.components => const Components(),
            LibrarySection.controls => const Controls(),
            LibrarySection.updates => const Updates(),
          },
        ),
      ],
    );
  }
}
