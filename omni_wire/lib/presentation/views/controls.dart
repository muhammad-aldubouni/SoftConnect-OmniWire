import 'package:google_fonts/google_fonts.dart';
import 'package:omni_wire/core/services_registeration.dart';
import 'package:omni_wire/core/themeing/themes.dart';
import 'package:omni_wire/domain/entities/control_definition.dart';
import 'package:omni_wire/presentation/viewmodels/controls_viewmodel.dart';
import 'package:omni_wire/presentation/widgets/app_preview_canvas.dart';
import 'package:omni_wire/presentation/widgets/empty_state.dart';
import 'package:omni_wire/presentation/widgets/form_card.dart';
import 'package:omni_wire/presentation/widgets/glass.dart';
import 'package:state_shell/material.dart';

/// Makes and edits the kinds of control apps can have.
class Controls extends StatefulWidget {
  const Controls({super.key});

  @override
  State<Controls> createState() => _ControlsState();
}

class _ControlsState extends State<Controls> {
  final ControlsViewmodel vm = serviceContainer.get();
  final _name = TextEditingController();
  String _base = 'switch';

  @override
  void initState() {
    super.initState();
    // After this frame: it notifies.
    WidgetsBinding.instance.addPostFrameCallback((_) => vm.open());
  }

  @override
  void dispose() {
    vm.leave();
    _name.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    Theme.of(context); // repaint when the theme changes
    return ListenableBuilder(
      listenable: vm,
      builder: (context, _) => Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: 12,
        children: [
          SizedBox(width: 210, child: GlassPanel(child: _list())),
          // Before the editor: the web view hides menus and notices drawn
          // over it, and those are on the right.
          Expanded(
            flex: 2,
            child: AppPreviewCanvas(
              previewUrl: vm.previewUrl,
              isLoading: vm.starting,
              error: vm.previewError,
              onReload: vm.reload,
            ),
          ),
          Expanded(flex: 3, child: GlassPanel(child: _editor())),
        ],
      ),
    );
  }

  Widget _list() => ListView(
    padding: const EdgeInsets.all(12),
    children: [
      for (final control in vm.controls)
        ListTile(
          dense: true,
          selected: control.name == vm.selected?.name,
          title: Text(control.name),
          subtitle: Text(control.status.label),
          trailing: control.builtIn
              ? const Icon(Icons.lock_outline, size: 16)
              : null,
          onTap: () => vm.select(control),
        ),
      const Divider(),
      formField('New control', _name, hint: 'Dimmer'),
      const SizedBox(height: 10),
      DropdownButtonFormField<String>(
        initialValue: _base,
        isExpanded: true,
        decoration: const InputDecoration(
          labelText: 'Start from',
          border: OutlineInputBorder(),
        ),
        items: [
          for (final control in vm.controls)
            DropdownMenuItem(value: control.name, child: Text(control.name)),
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

  /// The buttons and what they found stay put; only the form scrolls.
  Widget _editor() {
    final control = vm.definition;
    final info = vm.selected;
    return Padding(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: 10,
        children: control == null || info == null
            ? [
                ..._results(),
                const Padding(
                  padding: EdgeInsets.only(top: 40),
                  child: EmptyState(
                    icon: Icons.widgets_outlined,
                    title: 'No control selected',
                    hint: 'Pick one, or make a new one from one of them.',
                  ),
                ),
              ]
            : [
                Text(
                  control.name,
                  style: GoogleFonts.jetBrainsMono(
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                    color: EnterpriseColors.textBright,
                  ),
                ),
                if (info.builtIn)
                  formNote(
                    'Built-in: to change it, make a new control that starts '
                    'from it.',
                  )
                else
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      OutlinedButton(
                        onPressed: vm.busy ? null : vm.openCode,
                        child: const Text('Open code'),
                      ),
                      OutlinedButton(
                        onPressed: vm.busy ? null : vm.save,
                        child: const Text('Save'),
                      ),
                      OutlinedButton(
                        onPressed: vm.busy ? null : vm.check,
                        child: const Text('Check'),
                      ),
                      FilledButton(
                        onPressed: vm.busy ? null : vm.publish,
                        child: const Text('Publish'),
                      ),
                    ],
                  ),
                ..._results(),
                Expanded(
                  child: ListView(
                    children: [
                      // A built-in is shown, not changed.
                      IgnorePointer(
                        ignoring: info.builtIn || vm.busy,
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          spacing: 12,
                          children: [
                            _settings(control, info.builtIn),
                            _triggers(control, info.builtIn),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ],
      ),
    );
  }

  List<Widget> _results() => [
    if (vm.busy) ...[formNote(vm.working), const LinearProgressIndicator()],
    if (vm.problems.isNotEmpty)
      // A long compiler message must not push the form away.
      ConstrainedBox(
        constraints: const BoxConstraints(maxHeight: 120),
        child: SingleChildScrollView(
          child: SelectableText(
            vm.problems.join('\n'),
            style: TextStyle(color: EnterpriseColors.danger),
          ),
        ),
      ),
    if (vm.note.isNotEmpty) SelectableText(vm.note),
  ];

  Widget _settings(
    ControlDefinition control,
    bool locked,
  ) => FormCard(icon: Icons.tune, 'Settings', [
    formNote('What is filled in for each control of this kind.'),
    for (final setting in control.settings)
      Column(
        key: ValueKey((control, setting)),
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: 6,
        children: [
          Row(
            spacing: 6,
            children: [
              Expanded(
                child: _field(
                  'Shown as',
                  setting.label,
                  (text) => setting.label = text,
                ),
              ),
              Expanded(
                child: _field(
                  '${setting.kind.name} called',
                  setting.key,
                  (text) => setting.key = text,
                  // The app and the designer look for these two.
                  enabled: !['label', 'icon'].contains(setting.key),
                ),
              ),
              if (!locked && !['label', 'icon'].contains(setting.key))
                _remove(() => control.settings.remove(setting)),
            ],
          ),
          Row(
            spacing: 6,
            children: [
              Expanded(
                child: _field(
                  'Starts as',
                  setting.value,
                  (text) => setting.value = text,
                ),
              ),
              if (setting.kind == SettingKind.number) ...[
                Expanded(
                  child: _field(
                    'Lowest',
                    setting.min,
                    (text) => setting.min = text,
                  ),
                ),
                Expanded(
                  child: _field(
                    'Highest',
                    setting.max,
                    (text) => setting.max = text,
                  ),
                ),
              ],
              if (setting.kind == SettingKind.list)
                Expanded(
                  flex: 2,
                  child: _field(
                    'Choices, with commas',
                    [for (final item in setting.items) item.$1].join(', '),
                    (text) => setting.items = [
                      for (final word in text.split(','))
                        if (word.trim().isNotEmpty) (word.trim(), word.trim()),
                    ],
                  ),
                ),
            ],
          ),
          const Divider(),
        ],
      ),
    if (!locked)
      Wrap(
        spacing: 8,
        children: [
          for (final (title, kind) in const [
            ('Text', SettingKind.text),
            ('Number', SettingKind.number),
            ('List', SettingKind.list),
          ])
            TextButton.icon(
              icon: const Icon(Icons.add, size: 16),
              label: Text(title),
              onPressed: () {
                var number = control.settings.length;
                while (control.settings.any((s) => s.key == 'setting$number')) {
                  number++;
                }
                control.settings.add(
                  ControlSetting(
                    label: title,
                    key: 'setting$number',
                    kind: kind,
                    value: kind == SettingKind.number ? '0' : '',
                  ),
                );
                vm.edited(redraw: true);
              },
            ),
        ],
      ),
  ]);

  Widget _triggers(ControlDefinition control, bool locked) => FormCard(
    icon: Icons.bolt,
    'Triggers',
    [
      formNote(
        'What a workflow can wait for. In a condition, app_<id>_value is what '
        'the control sent, app_<id>_changed is true when it just did, and '
        '@<id>.name@ is a setting.',
      ),
      for (final trigger in control.triggers)
        Row(
          key: ValueKey((control, trigger)),
          spacing: 6,
          children: [
            if (trigger.custom != null)
              Expanded(
                child: formNote('${trigger.name}: written in control.json'),
              )
            else ...[
              Expanded(
                child: _field(
                  'Name, after the control\'s',
                  trigger.name,
                  (text) => trigger.name = text,
                ),
              ),
              Expanded(
                flex: 2,
                child: _field(
                  trigger.needsValue
                      ? r'Condition, $level is the number'
                      : 'Condition (C++)',
                  trigger.condition,
                  (text) => trigger.condition = text,
                ),
              ),
            ],
            if (!locked) _remove(() => control.triggers.remove(trigger)),
          ],
        ),
      if (!locked)
        Wrap(
          spacing: 8,
          children: [
            for (final (title, name, condition, level) in const [
              ('Changes', 'changes', 'app_<id>_changed', false),
              ('Equals', 'is on', 'app_<id>_value == "1"', false),
              (
                'Above',
                'is above',
                r'app_<id>_value.length() && app_<id>_value.toFloat() > $level',
                true,
              ),
              (
                'Below',
                'is below',
                r'app_<id>_value.length() && app_<id>_value.toFloat() < $level',
                true,
              ),
              ('Custom', '', '', false),
            ])
              TextButton.icon(
                icon: const Icon(Icons.add, size: 16),
                label: Text(title),
                onPressed: () {
                  control.triggers.add(
                    ControlTrigger(
                      name: name,
                      condition: condition,
                      needsValue: level,
                    ),
                  );
                  vm.edited(redraw: true);
                },
              ),
          ],
        ),
    ],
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
    bool enabled = true,
  }) => TextFormField(
    initialValue: value,
    enabled: enabled,
    autocorrect: false,
    style: TextStyle(color: EnterpriseColors.textBright, fontSize: 13),
    decoration: InputDecoration(
      labelText: label,
      isDense: true,
      border: const OutlineInputBorder(),
    ),
    onChanged: (text) {
      changed(text);
      vm.edited();
    },
  );
}
