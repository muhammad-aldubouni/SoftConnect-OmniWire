import 'package:google_fonts/google_fonts.dart';
import 'package:omni_wire/core/services_registeration.dart';
import 'package:omni_wire/core/themeing/themes.dart';
import 'package:omni_wire/presentation/viewmodels/boards_viewmodel.dart';
import 'package:omni_wire/presentation/widgets/empty_state.dart';
import 'package:omni_wire/presentation/widgets/form_card.dart';
import 'package:omni_wire/presentation/widgets/glass.dart';
import 'package:state_shell/material.dart';

/// The boards the IDE can build for.
class Boards extends StatefulWidget {
  const Boards({super.key});

  @override
  State<Boards> createState() => _BoardsState();
}

class _BoardsState extends State<Boards> {
  final BoardsViewmodel vm = serviceContainer.get();
  final _name = TextEditingController();
  String _base = 'esp32';

  @override
  void initState() {
    super.initState();
    // After this frame: it notifies.
    WidgetsBinding.instance.addPostFrameCallback((_) => vm.open());
  }

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    Theme.of(context);
    return ListenableBuilder(
      listenable: vm,
      builder: (context, _) => Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: 12,
        children: [
          SizedBox(width: 210, child: GlassPanel(child: _list())),
          Expanded(child: GlassPanel(child: _editor())),
        ],
      ),
    );
  }

  Widget _list() => ListView(
    padding: const EdgeInsets.all(12),
    children: [
      for (final board in vm.boards)
        ListTile(
          dense: true,
          selected: board.name == vm.form?.name,
          title: Text(board.label),
          subtitle: Text(
            vm.unsaved.containsKey(board.name) ? 'Not saved' : board.name,
          ),
          trailing: vm.service.builtIn(board.name)
              ? const Icon(Icons.lock_outline, size: 16)
              : null,
          onTap: () => vm.select(board.name),
        ),
      const Divider(),
      formField('New board', _name, hint: 'esp32s3'),
      const SizedBox(height: 10),
      DropdownButtonFormField<String>(
        initialValue: _base,
        isExpanded: true,
        decoration: const InputDecoration(
          labelText: 'Start from',
          border: OutlineInputBorder(),
        ),
        items: [
          for (final board in vm.boards)
            DropdownMenuItem(value: board.name, child: Text(board.label)),
        ],
        onChanged: (name) => _base = name!,
      ),
      const SizedBox(height: 10),
      OutlinedButton.icon(
        onPressed: vm.busy ? null : () => vm.create(_name.text, _base),
        icon: const Icon(Icons.add, size: 16),
        label: const Text('Create'),
      ),
    ],
  );

  Widget _editor() {
    final form = vm.form;
    final results = formResults(
      working: vm.working,
      problems: vm.problems,
      note: vm.note,
    );
    return Padding(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: 10,
        children: form == null
            ? [
                ...results,
                const EmptyState(
                  icon: Icons.memory,
                  title: 'No board selected',
                  hint: 'Pick one, or make a new one.',
                ),
              ]
            : [
                Row(
                  spacing: 8,
                  children: [
                    Expanded(
                      child: Text(
                        form.name,
                        style: GoogleFonts.jetBrainsMono(
                          fontSize: 18,
                          fontWeight: FontWeight.bold,
                          color: EnterpriseColors.textBright,
                        ),
                      ),
                    ),
                    if (!vm.locked)
                      FilledButton(
                        onPressed: vm.busy ? null : vm.save,
                        child: const Text('Save'),
                      ),
                    OutlinedButton(
                      onPressed: vm.busy ? null : vm.installCompiler,
                      child: const Text('Install compiler'),
                    ),
                  ],
                ),
                if (vm.locked)
                  formNote(
                    'Built-in: to change it, make a new board that starts from '
                    'it.',
                  ),
                ...results,
                Expanded(
                  child: ListView(
                    key: ObjectKey(form),
                    children: [
                      IgnorePointer(
                        ignoring: vm.locked || vm.busy,
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          spacing: 12,
                          children: _forms(form),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
      ),
    );
  }

  List<Widget> _forms(BoardForm form) => [
    FormCard(icon: Icons.memory, 'Compiler', [
      _field('Name in lists', form.label, (t) => form.label = t),
      _field(
        'arduino-cli board name (FQBN)',
        form.fqbn,
        (t) => form.fqbn = t,
        hint: 'esp32:esp32:esp32s3',
      ),
      _field(
        'Package index address, if not one of Arduino\'s',
        form.indexUrl,
        (t) => form.indexUrl = t,
      ),
      DropdownButtonFormField<String?>(
        initialValue: form.wifi,
        decoration: const InputDecoration(
          labelText: 'Wi-Fi',
          border: OutlineInputBorder(),
        ),
        items: [
          const DropdownMenuItem(value: null, child: Text('None')),
          for (final family in vm.families)
            DropdownMenuItem(value: family.name, child: Text(family.label)),
          // Named in the file, with no file of its own.
          if (form.wifi != null &&
              !vm.families.any((family) => family.name == form.wifi))
            DropdownMenuItem(value: form.wifi, child: Text(form.wifi!)),
        ],
        onChanged: (wifi) {
          form.wifi = wifi;
          vm.edited(redraw: true);
        },
      ),
      if (form.wifi != null) ...[
        _field(
          'Pins that cannot read analog while Wi-Fi is on, with commas',
          form.analogPins,
          (t) => form.analogPins = t,
        ),
        _field(
          'What to use instead',
          form.analogHint,
          (t) => form.analogHint = t,
        ),
      ],
    ]),
    FormCard(icon: Icons.cable, 'Pin groups', [
      formNote(
        'Components ask for a group by its name. One "pin: note" to a line.',
      ),
      for (final group in form.groups)
        Row(
          key: ObjectKey(group),
          crossAxisAlignment: CrossAxisAlignment.start,
          spacing: 6,
          children: [
            Expanded(child: _field('Group', group.name, (t) => group.name = t)),
            Expanded(
              flex: 3,
              child: _field(
                'Pins',
                group.pins,
                (t) => group.pins = t,
                lines: 6,
              ),
            ),
            if (!vm.locked)
              IconButton(
                tooltip: 'Remove',
                onPressed: () {
                  form.groups.remove(group);
                  vm.edited(redraw: true);
                },
                icon: const Icon(Icons.delete_outline, size: 18),
              ),
          ],
        ),
      if (!vm.locked)
        Align(
          alignment: Alignment.centerLeft,
          child: TextButton.icon(
            icon: const Icon(Icons.add, size: 16),
            label: const Text('Group'),
            onPressed: () {
              form.groups.add(PinGroup('', ''));
              vm.edited(redraw: true);
            },
          ),
        ),
    ]),
  ];

  Widget _field(
    String label,
    String value,
    ValueChanged<String> changed, {
    int? lines = 1,
    String? hint,
  }) => draftField(
    label,
    value,
    (text) {
      changed(text);
      vm.edited();
    },
    lines: lines,
    hint: hint,
  );
}
