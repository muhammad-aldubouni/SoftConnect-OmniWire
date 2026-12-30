import 'dart:async';

import 'package:google_fonts/google_fonts.dart';
import 'package:omni_wire/core/services_registeration.dart';
import 'package:omni_wire/core/themeing/themes.dart';
import 'package:omni_wire/presentation/viewmodels/firmware_viewmodel.dart';
import 'package:omni_wire/presentation/widgets/empty_state.dart';
import 'package:state_shell/material.dart';

/// The generated sketch, with compile and upload.
class Firmware extends StatefulWidget {
  const Firmware({super.key});

  @override
  State<Firmware> createState() => _FirmwareState();
}

class _FirmwareState extends State<Firmware> {
  final vm = serviceContainer.get<FirmwareViewmodel>();

  @override
  void initState() {
    super.initState();
    unawaited(vm.refreshPorts());
  }

  @override
  Widget build(BuildContext context) {
    Theme.of(context); // repaint when the theme changes
    return Expanded(
      child: ListenableBuilder(
        listenable: vm,
        builder: (context, _) {
          final sketch = vm.preview();
          final ready = !vm.busy && sketch.error.isEmpty;
          return Padding(
            padding: const EdgeInsets.all(12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              spacing: 10,
              children: [
                _card(
                  Wrap(
                    spacing: 12,
                    runSpacing: 8,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      Icon(Icons.usb, color: EnterpriseColors.textMuted),
                      DropdownButton<String>(
                        value: vm.port,
                        hint: const Text('No serial port'),
                        underline: const SizedBox.shrink(),
                        items: [
                          for (final port in vm.ports)
                            DropdownMenuItem(value: port, child: Text(port)),
                        ],
                        onChanged: vm.selectPort,
                      ),
                      IconButton(
                        tooltip: 'Refresh ports',
                        onPressed: vm.refreshPorts,
                        icon: const Icon(Icons.refresh),
                      ),
                      OutlinedButton.icon(
                        onPressed: ready ? () => vm.build(upload: false) : null,
                        icon: const Icon(Icons.build_outlined, size: 18),
                        label: const Text('Compile'),
                      ),
                      FilledButton.icon(
                        onPressed: ready ? () => vm.build(upload: true) : null,
                        icon: const Icon(Icons.upload, size: 18),
                        label: const Text('Upload'),
                      ),
                      if (vm.flashUsed != null)
                        _meter('Program memory', vm.flashUsed!),
                      if (vm.ramUsed != null) _meter('RAM', vm.ramUsed!),
                    ],
                  ),
                ),
                if (sketch.error.isNotEmpty)
                  _card(
                    Row(
                      spacing: 10,
                      children: [
                        Icon(
                          Icons.warning_amber,
                          color: EnterpriseColors.actionAccent,
                        ),
                        Expanded(child: SelectableText(sketch.error)),
                      ],
                    ),
                  ),
                Expanded(
                  flex: 3,
                  child: _panel(
                    'sketch.ino',
                    sketch.code,
                    const EmptyState(icon: Icons.code, title: 'No code yet'),
                  ),
                ),
                Expanded(
                  flex: 2,
                  child: _panel(
                    'Build output',
                    vm.log.join('\n'),
                    Center(
                      child: Text(
                        'Compile or upload to see the output here.',
                        style: TextStyle(color: EnterpriseColors.textMuted),
                      ),
                    ),
                    // Newest lines at the bottom, and scrolled into view.
                    reverse: true,
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }

  Widget _meter(String label, double used) => SizedBox(
    width: 170,
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: 4,
      children: [
        Text(
          '$label ${(used * 100).round()}%',
          style: TextStyle(color: EnterpriseColors.textMuted, fontSize: 12),
        ),
        LinearProgressIndicator(
          value: used,
          minHeight: 6,
          color: used > 0.9 ? EnterpriseColors.danger : EnterpriseColors.green,
        ),
      ],
    ),
  );

  BoxDecoration get _box => BoxDecoration(
    color: EnterpriseColors.surface,
    borderRadius: BorderRadius.circular(EnterpriseColors.radius),
    border: Border.all(color: EnterpriseColors.border),
  );

  Widget _card(Widget child) => Container(
    decoration: _box,
    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
    child: child,
  );

  Widget _panel(
    String title,
    String text,
    Widget empty, {
    bool reverse = false,
  }) => Container(
    decoration: _box,
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(14, 8, 14, 8),
          child: Text(
            title,
            style: TextStyle(
              color: EnterpriseColors.textMuted,
              fontWeight: FontWeight.w600,
              fontSize: 12,
            ),
          ),
        ),
        Divider(height: 1, color: EnterpriseColors.border),
        Expanded(
          child: text.isEmpty
              ? empty
              : SingleChildScrollView(
                  reverse: reverse,
                  padding: const EdgeInsets.all(14),
                  child: SelectableText(
                    text,
                    style: GoogleFonts.jetBrainsMono(
                      fontSize: 12,
                      color: EnterpriseColors.textPrimary,
                    ),
                  ),
                ),
        ),
      ],
    ),
  );
}
