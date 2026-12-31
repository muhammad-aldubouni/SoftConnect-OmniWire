import 'dart:async';

import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:omni_wire/core/services_registeration.dart';
import 'package:omni_wire/core/themeing/themes.dart';
import 'package:omni_wire/domain/entities/broker_settings.dart';
import 'package:omni_wire/presentation/viewmodels/broker_viewmodel.dart';
import 'package:omni_wire/presentation/viewmodels/connection_viewmodel.dart';
import 'package:omni_wire/presentation/widgets/empty_state.dart';
import 'package:omni_wire/presentation/widgets/form_card.dart';
import 'package:state_shell/material.dart';

/// The Broker tab: the project's own broker.
class Broker extends StatelessWidget {
  const Broker({super.key});

  @override
  Widget build(BuildContext context) {
    Theme.of(context);
    final vm = serviceContainer.get<BrokerViewmodel>();
    return Expanded(
      child: ListenableBuilder(
        listenable: vm,
        builder: (context, _) => vm.directory == null
            ? const EmptyState(
                icon: Icons.dns_outlined,
                title: 'No project open',
                hint: 'Create or open a project to set up its broker.',
              )
            : BrokerForm(key: ValueKey((vm.directory, vm.revision)), vm: vm),
      ),
    );
  }
}

class BrokerForm extends StatefulWidget {
  const BrokerForm({super.key, required this.vm});

  final BrokerViewmodel vm;

  @override
  State<BrokerForm> createState() => _BrokerFormState();
}

class _BrokerFormState extends State<BrokerForm> {
  late final BrokerSettings saved = widget.vm.load();
  late final host = TextEditingController(text: saved.host);
  late final listen = TextEditingController(text: saved.listen);
  late final tcp = TextEditingController(text: saved.tcpPort);
  late final mqtts = TextEditingController(text: saved.mqttsPort);
  late final ws = TextEditingController(text: saved.wsPort);
  late final wss = TextEditingController(text: saved.wssPort);
  final login = TextEditingController();
  List<String> addresses = [];

  @override
  void initState() {
    super.initState();
    unawaited(
      localAddresses().then((found) {
        if (!mounted) return;
        setState(() => addresses = found);
        // At home this is the address to use; a server's domain is typed.
        if (host.text.isEmpty && found.isNotEmpty) host.text = found.first;
      }),
    );
  }

  @override
  void dispose() {
    for (final field in [host, listen, tcp, mqtts, ws, wss, login]) {
      field.dispose();
    }
    super.dispose();
  }

  BrokerSettings get settings => BrokerSettings(
    host: host.text.trim(),
    listen: listen.text.trim(),
    tcpPort: tcp.text.trim(),
    mqttsPort: mqtts.text.trim(),
    wsPort: ws.text.trim(),
    wssPort: wss.text.trim(),
  );

  Future<bool> confirm(String title, String message) async =>
      await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
          title: Text(title),
          content: Text(message),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(context, true),
              child: const Text('Continue'),
            ),
          ],
        ),
      ) ??
      false;

  void copy(String text) {
    unawaited(Clipboard.setData(ClipboardData(text: text)));
    widget.vm.notices.info('Copied.');
  }

  Widget row(List<Widget> fields) => Row(
    spacing: 12,
    children: [for (final field in fields) Expanded(child: field)],
  );

  Widget mono(String text) => SelectableText(
    text,
    style: GoogleFonts.jetBrainsMono(
      color: EnterpriseColors.textBright,
      fontSize: 12,
    ),
  );

  @override
  Widget build(BuildContext context) {
    Theme.of(context);
    final vm = widget.vm;
    final idle = !vm.busy;
    final authority = vm.authority;
    final added = vm.added;
    return SingleChildScrollView(
      padding: const EdgeInsets.all(12),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 640),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: 12,
            children: [
              FormCard('Status', [
                Row(
                  spacing: 8,
                  children: [
                    Icon(
                      Icons.circle,
                      size: 12,
                      color: vm.running
                          ? Colors.green
                          : EnterpriseColors.textMuted,
                    ),
                    Expanded(
                      child: Text(
                        vm.busy
                            ? 'Working…'
                            : vm.running
                            ? 'Running'
                            : 'Stopped',
                        style: TextStyle(color: EnterpriseColors.textBright),
                      ),
                    ),
                    if (vm.running)
                      OutlinedButton(
                        onPressed: idle ? () => unawaited(vm.stop()) : null,
                        child: const Text('Stop'),
                      ),
                    FilledButton(
                      onPressed: idle
                          ? () => unawaited(vm.start(settings))
                          : null,
                      child: Text(vm.running ? 'Restart' : 'Start'),
                    ),
                  ],
                ),
                if (vm.stale) formNote('Restart to apply the changes.'),
                if (vm.output.isNotEmpty) mono(vm.output),
              ]),
              FormCard('Settings', [
                formField(
                  'Server name or IP (what the board and app connect to)',
                  host,
                  hint: '192.168.1.10 or mqtt.example.com',
                ),
                if (addresses.isNotEmpty)
                  Wrap(
                    spacing: 8,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      formNote('This computer:'),
                      for (final address in addresses)
                        ActionChip(
                          label: Text(address),
                          onPressed: () => host.text = address,
                        ),
                    ],
                  ),
                formField(
                  'Listen on (empty: every address)',
                  listen,
                  hint: 'empty',
                ),
                row([
                  formField('MQTT port', tcp, hint: 'off'),
                  formField('MQTTS port', mqtts, hint: 'off'),
                ]),
                row([
                  formField('WebSocket port', ws, hint: 'off'),
                  formField('Secure WebSocket port', wss, hint: 'off'),
                ]),
                formNote(
                  'The board uses MQTT or MQTTS, the app a WebSocket. MQTT and '
                  'WebSocket send passwords unencrypted.',
                ),
                Align(
                  alignment: Alignment.centerRight,
                  child: FilledButton.icon(
                    onPressed: () {
                      if (vm.save(settings)) {
                        vm.notices.success('Broker settings saved.');
                      }
                    },
                    icon: const Icon(Icons.save_outlined, size: 18),
                    label: const Text('Save'),
                  ),
                ),
              ]),
              FormCard('Certificates', [
                formNote(
                  authority == null
                      ? 'Needed for MQTTS and the secure WebSocket. They are '
                            'self-signed: a board accepts them, a phone or '
                            'browser only after installing ca.crt.'
                      : 'Made. After changing the server name, update them.',
                ),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    FilledButton(
                      onPressed: idle
                          ? () => unawaited(vm.makeCertificates(settings))
                          : null,
                      child: Text(
                        authority == null ? 'Generate' : 'Update for server',
                      ),
                    ),
                    if (authority != null) ...[
                      OutlinedButton(
                        onPressed: () => copy(authority),
                        child: const Text('Copy ca.crt'),
                      ),
                      OutlinedButton(
                        onPressed: idle
                            ? () async {
                                if (await confirm(
                                  'New certificate authority?',
                                  'Every board and device needs the new ca.crt '
                                      'before it can connect again.',
                                )) {
                                  await vm.makeCertificates(
                                    settings,
                                    newAuthority: true,
                                  );
                                }
                              }
                            : null,
                        child: const Text('New authority'),
                      ),
                    ],
                  ],
                ),
              ]),
              FormCard('Logins', [
                for (final entry in vm.logins)
                  Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              entry.name,
                              style: TextStyle(
                                color: EnterpriseColors.textBright,
                              ),
                            ),
                            formNote(entry.topics.join(', ')),
                          ],
                        ),
                      ),
                      IconButton(
                        tooltip: 'Remove ${entry.name}',
                        icon: const Icon(Icons.delete_outline),
                        color: EnterpriseColors.textMuted,
                        onPressed: () async {
                          if (await confirm(
                            'Remove ${entry.name}?',
                            'Whatever uses this login can no longer connect.',
                          )) {
                            vm.removeLogin(entry.name);
                          }
                        },
                      ),
                    ],
                  ),
                Row(
                  spacing: 8,
                  children: [
                    Expanded(
                      child: formField('New login', login, hint: 'board'),
                    ),
                    FilledButton(
                      onPressed: idle
                          ? () async {
                              await vm.addLogin(login.text.trim());
                              login.clear();
                            }
                          : null,
                      child: const Text('Add'),
                    ),
                  ],
                ),
                if (added != null) ...[
                  formNote(
                    'Password of ${added.name}. Copy it now; it is not shown '
                    'again after OmniWire closes.',
                  ),
                  mono(added.password),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      OutlinedButton(
                        onPressed: () => copy(added.password),
                        child: const Text('Copy password'),
                      ),
                      OutlinedButton(
                        onPressed: () => vm.useForBoard(settings),
                        child: const Text('Use for the board'),
                      ),
                    ],
                  ),
                ],
              ]),
              FormCard('Run it on a server', [
                formNote(
                  'Copy the project\'s broker folder to a Linux server and '
                  'start run.sh, which is written when a secure port is set. '
                  'Leave certs/ca.key behind.',
                ),
              ]),
            ],
          ),
        ),
      ),
    );
  }
}
