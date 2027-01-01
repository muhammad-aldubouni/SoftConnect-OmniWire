import 'package:google_fonts/google_fonts.dart';
import 'package:omni_wire/core/services_registeration.dart';
import 'package:omni_wire/core/themeing/themes.dart';
import 'package:omni_wire/presentation/viewmodels/wifi_viewmodel.dart';
import 'package:omni_wire/presentation/widgets/empty_state.dart';
import 'package:omni_wire/presentation/widgets/form_card.dart';
import 'package:omni_wire/presentation/widgets/glass.dart';
import 'package:state_shell/material.dart';

/// How each kind of board joins the Wi-Fi and reaches the broker.
class Wifi extends StatefulWidget {
  const Wifi({super.key});

  @override
  State<Wifi> createState() => _WifiState();
}

class _WifiState extends State<Wifi> {
  final WifiViewmodel vm = serviceContainer.get();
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
      for (final family in vm.families)
        ListTile(
          dense: true,
          selected: family.name == vm.form?.name,
          title: Text(family.label),
          subtitle: Text(
            vm.unsaved.containsKey(family.name) ? 'Not saved' : family.name,
          ),
          trailing: vm.service.builtIn(family.name)
              ? const Icon(Icons.lock_outline, size: 16)
              : null,
          onTap: () => vm.select(family.name),
        ),
      const Divider(),
      formField('New Wi-Fi family', _name, hint: 'esp8266'),
      const SizedBox(height: 10),
      DropdownButtonFormField<String>(
        initialValue: _base,
        isExpanded: true,
        decoration: const InputDecoration(
          labelText: 'Start from',
          border: OutlineInputBorder(),
        ),
        items: [
          for (final family in vm.families)
            DropdownMenuItem(value: family.name, child: Text(family.label)),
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
                  icon: Icons.wifi,
                  title: 'Nothing selected',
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
                      onPressed: vm.busy ? null : vm.check,
                      child: const Text('Check'),
                    ),
                  ],
                ),
                if (vm.locked)
                  formNote(
                    'Built-in: to change it, make a new one that starts from '
                    'it.',
                  ),
                ...results,
                Expanded(
                  child: ListView(
                    key: ObjectKey(form),
                    children: [
                      IgnorePointer(
                        ignoring: vm.locked || vm.busy,
                        child: FormCard(icon: Icons.wifi, 'Connection code', [
                          formNote(
                            'C++ that differs between chips. Receiving the app '
                            'controls\' values is added by the IDE.',
                          ),
                          _field(
                            'Name in lists',
                            form.label,
                            (t) => form.label = t,
                          ),
                          _field(
                            'Includes',
                            form.includes,
                            (t) => form.includes = t,
                          ),
                          _field(
                            'Declare omniNet, encrypted',
                            form.secureClient,
                            (t) => form.secureClient = t,
                          ),
                          _field(
                            'Declare omniNet, not encrypted',
                            form.plainClient,
                            (t) => form.plainClient = t,
                          ),
                          _field(
                            'Join the Wi-Fi, in setup',
                            form.start,
                            (t) => form.start = t,
                          ),
                          _field(
                            'Encrypted setup',
                            form.secureSetup,
                            (t) => form.secureSetup = t,
                          ),
                          _field(
                            'Board ID, a String',
                            form.boardId,
                            (t) => form.boardId = t,
                          ),
                          _field(
                            'Every loop, before connecting (may return, must not wait)',
                            form.beforeConnect,
                            (t) => form.beforeConnect = t,
                          ),
                        ]),
                      ),
                    ],
                  ),
                ),
              ],
      ),
    );
  }

  Widget _field(String label, String value, ValueChanged<String> changed) =>
      draftField(label, value, (text) {
        changed(text);
        vm.edited();
      }, lines: null);
}
