import 'package:google_fonts/google_fonts.dart';
import 'package:omni_wire/core/services_registeration.dart';
import 'package:omni_wire/core/themeing/themes.dart';
import 'package:omni_wire/domain/entities/component_draft.dart';
import 'package:omni_wire/presentation/viewmodels/components_viewmodel.dart';
import 'package:omni_wire/presentation/widgets/empty_state.dart';
import 'package:omni_wire/presentation/widgets/form_card.dart';
import 'package:omni_wire/presentation/widgets/glass.dart';
import 'package:state_shell/material.dart';

/// Makes and edits the parts a board can be wired to.
class Components extends StatefulWidget {
  const Components({super.key});

  @override
  State<Components> createState() => _ComponentsState();
}

class _ComponentsState extends State<Components> {
  final ComponentsViewmodel vm = serviceContainer.get();
  final _name = TextEditingController();
  String? _base;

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
      for (final name in vm.names)
        ListTile(
          dense: true,
          selected: name == vm.draft?.name,
          title: Text(name),
          subtitle: Text(
            vm.unsaved.containsKey(name)
                ? 'Not saved'
                : vm.service.builtIn(name)
                ? 'Built-in'
                : 'Yours',
          ),
          trailing: vm.service.builtIn(name)
              ? const Icon(Icons.lock_outline, size: 16)
              : null,
          onTap: () => vm.select(name),
        ),
      const Divider(),
      formField('New component', _name, hint: 'relay'),
      const SizedBox(height: 10),
      DropdownButtonFormField<String?>(
        initialValue: _base,
        isExpanded: true,
        decoration: const InputDecoration(
          labelText: 'Start from',
          border: OutlineInputBorder(),
        ),
        items: [
          const DropdownMenuItem(value: null, child: Text('Nothing')),
          for (final name in vm.names)
            DropdownMenuItem(value: name, child: Text(name)),
        ],
        onChanged: (name) => _base = name,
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
    final draft = vm.draft;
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
        children: draft == null
            ? [
                ...results,
                const EmptyState(
                  icon: Icons.developer_board,
                  title: 'No component selected',
                  hint: 'Pick one, or make a new one.',
                ),
              ]
            : [
                Row(
                  spacing: 8,
                  children: [
                    Expanded(
                      child: Text(
                        draft.name,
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
                      onPressed: vm.busy ? null : vm.check,
                      child: const Text('Check'),
                    ),
                  ],
                ),
                if (vm.locked)
                  formNote(
                    'Built-in: to change it, make a new component that starts '
                    'from it.',
                  ),
                ...results,
                Expanded(
                  // Keyed, so that another component fills the fields anew.
                  child: ListView(
                    key: ObjectKey(draft),
                    children: [
                      // A built-in is shown, not changed.
                      IgnorePointer(
                        ignoring: vm.locked || vm.busy,
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          spacing: 12,
                          children: _forms(draft),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
      ),
    );
  }

  List<Widget> _forms(ComponentDraft draft) => [
    FormCard(icon: Icons.developer_board, 'Boards', [
      formNote(
        'Tick the boards it works on. A library line is its name, then its '
        'https:// address if Arduino does not list it.',
      ),
      for (final board in vm.boards) ...[
        CheckboxListTile(
          dense: true,
          contentPadding: EdgeInsets.zero,
          controlAffinity: ListTileControlAffinity.leading,
          title: Text(board.label),
          value: draft.boards.containsKey(board.name),
          onChanged: (on) => vm.tick(board.name, on!),
        ),
        if (draft.boards[board.name] case final support?)
          Row(
            key: ObjectKey(support),
            crossAxisAlignment: CrossAxisAlignment.start,
            spacing: 8,
            children: [
              Expanded(
                child: _field(
                  'Libraries',
                  support.libraries,
                  (text) => support.libraries = text,
                  lines: null,
                ),
              ),
              Expanded(
                child: _field(
                  'Includes',
                  support.includes,
                  (text) => support.includes = text,
                  lines: null,
                  hint: '#include <Servo.h>',
                ),
              ),
            ],
          ),
      ],
    ]),
    FormCard(icon: Icons.play_arrow, 'Variables and setup', [
      formNote(
        'Write <id> in every variable name, such as relay_<id>_pin, so that '
        'two of the same part can be used.',
      ),
      for (final block in draft.globals)
        _block(block, () => draft.globals.remove(block)),
      _add('Variables', () {
        draft.globals.add(BlockDraft(name: '${draft.name}_<id> variables'));
      }),
      _block(draft.setup, null),
    ]),
    FormCard(icon: Icons.flash_on, 'Actions', [
      formNote('What a workflow can make it do.'),
      for (final block in draft.actions)
        _block(block, () => draft.actions.remove(block)),
      _add('Action', () {
        draft.actions.add(BlockDraft(name: '${draft.name}_<id>: '));
      }),
    ]),
    FormCard(icon: Icons.bolt, 'Triggers', [
      formNote(
        'What a workflow can wait for. <code_block> marks where its actions '
        'go.',
      ),
      for (final block in draft.triggers)
        _block(block, () => draft.triggers.remove(block)),
      _add('Trigger', () {
        draft.triggers.add(
          BlockDraft(
            name: '${draft.name}_<id> ',
            code: 'if () {\n\t<code_block>\n}',
          ),
        );
      }),
    ]),
  ];

  Widget _add(String title, VoidCallback add) => vm.locked
      ? const SizedBox.shrink()
      : Align(
          alignment: Alignment.centerLeft,
          child: TextButton.icon(
            icon: const Icon(Icons.add, size: 16),
            label: Text(title),
            onPressed: () {
              add();
              vm.edited(redraw: true);
            },
          ),
        );

  Widget _block(BlockDraft block, VoidCallback? remove) => Column(
    key: ObjectKey(block),
    crossAxisAlignment: CrossAxisAlignment.stretch,
    spacing: 8,
    children: [
      Row(
        spacing: 6,
        children: [
          Expanded(
            child: _field('Name', block.name, (text) => block.name = text),
          ),
          if (!vm.locked && remove != null) _remove(remove),
        ],
      ),
      _field('Code', block.code, (text) => block.code = text, lines: null),
      if (block.boardCode.isNotEmpty)
        formNote(
          'Other code for ${block.boardCode.keys.join(', ')} is in the file.',
        ),
      for (final selection in block.selections) _selection(block, selection),
      _add('Value to fill in', () {
        block.selections.add(
          SelectionDraft(name: 'Value', token: r'$value_<id>'),
        );
      }),
      const Divider(),
    ],
  );

  Widget _selection(BlockDraft block, SelectionDraft selection) => Padding(
    key: ObjectKey(selection),
    padding: const EdgeInsets.only(left: 16),
    child: Column(
      spacing: 6,
      children: [
        Row(
          spacing: 6,
          children: [
            Expanded(
              child: _field(
                'Shown as',
                selection.name,
                (text) => selection.name = text,
              ),
            ),
            Expanded(
              child: _field(
                'Replaces in the code',
                selection.token,
                (text) => selection.token = text,
              ),
            ),
            SizedBox(
              width: 120,
              child: DropdownButtonFormField<bool>(
                initialValue: selection.choice,
                isExpanded: true,
                items: const [
                  DropdownMenuItem(value: false, child: Text('Number')),
                  DropdownMenuItem(value: true, child: Text('Choice')),
                ],
                onChanged: (choice) {
                  selection.choice = choice!;
                  vm.edited(redraw: true);
                },
              ),
            ),
            if (!vm.locked) _remove(() => block.selections.remove(selection)),
          ],
        ),
        if (!selection.choice)
          _field(
            'Lowest:highest',
            selection.range,
            (text) => selection.range = text,
          )
        else
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            spacing: 6,
            children: [
              Expanded(
                child: _field(
                  'Pin group of the board',
                  selection.pins,
                  (text) => selection.pins = text,
                  hint: 'output',
                ),
              ),
              Expanded(
                flex: 2,
                child: _field(
                  'Or choices, one "value: note" a line',
                  selection.choices,
                  (text) => selection.choices = text,
                  lines: null,
                ),
              ),
            ],
          ),
      ],
    ),
  );

  Widget _remove(VoidCallback remove) => IconButton(
    tooltip: 'Remove',
    onPressed: () {
      remove();
      vm.edited(redraw: true);
    },
    icon: const Icon(Icons.delete_outline, size: 18),
  );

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
