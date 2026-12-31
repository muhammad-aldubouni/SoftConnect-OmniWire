import 'dart:async';

import 'package:omni_wire/core/services_registeration.dart';
import 'package:omni_wire/core/themeing/themes.dart';
import 'package:omni_wire/domain/entities/connection_settings.dart';
import 'package:omni_wire/presentation/viewmodels/connection_viewmodel.dart';
import 'package:omni_wire/presentation/widgets/empty_state.dart';
import 'package:omni_wire/presentation/widgets/form_card.dart';
import 'package:state_shell/material.dart';

/// The Connection tab: the board's Wi-Fi and broker.
class Connection extends StatelessWidget {
  const Connection({super.key});

  @override
  Widget build(BuildContext context) {
    Theme.of(context); // repaint when the theme changes
    final vm = serviceContainer.get<ConnectionViewmodel>();
    return Expanded(
      child: ListenableBuilder(
        listenable: vm,
        builder: (context, _) => vm.directory == null
            ? const EmptyState(
                icon: Icons.wifi_off,
                title: 'No project open',
                hint: 'Create or open a project to set up its connection.',
              )
            // Another project gets fresh fields.
            : ConnectionForm(key: ValueKey(vm.directory), vm: vm),
      ),
    );
  }
}

class ConnectionForm extends StatefulWidget {
  const ConnectionForm({super.key, required this.vm});

  final ConnectionViewmodel vm;

  @override
  State<ConnectionForm> createState() => _ConnectionFormState();
}

class _ConnectionFormState extends State<ConnectionForm> {
  late final ConnectionSettings saved = widget.vm.load();
  late final wifiName = TextEditingController(text: saved.wifiName);
  late final wifiPassword = TextEditingController(text: saved.wifiPassword);
  late final host = TextEditingController(text: saved.host);
  late final port = TextEditingController(text: saved.port);
  late final caCertificate = TextEditingController(text: saved.caCertificate);
  late final username = TextEditingController(text: saved.username);
  late final password = TextEditingController(text: saved.password);
  late bool secure = saved.secure;
  late bool custom = saved.custom;
  List<String> addresses = [];

  @override
  void initState() {
    super.initState();
    unawaited(
      widget.vm.addresses().then((found) {
        if (mounted) setState(() => addresses = found);
      }),
    );
  }

  @override
  void dispose() {
    for (final field in [
      wifiName,
      wifiPassword,
      host,
      port,
      caCertificate,
      username,
      password,
    ]) {
      field.dispose();
    }
    super.dispose();
  }

  void save() => widget.vm.save(
    ConnectionSettings(
      wifiName: wifiName.text,
      wifiPassword: wifiPassword.text,
      host: host.text.trim(),
      port: port.text.trim(),
      secure: secure,
      caCertificate: caCertificate.text.trim(),
      username: username.text.trim(),
      password: password.text,
      custom: custom,
    ),
  );

  @override
  Widget build(BuildContext context) {
    Theme.of(context);
    return SingleChildScrollView(
      padding: const EdgeInsets.all(12),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 640),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: 12,
            children: [
              FormCard('Wi-Fi', [
                formField('Wi-Fi name', wifiName),
                formField('Wi-Fi password', wifiPassword, hidden: true),
                formNote('The ESP32 joins 2.4 GHz networks only.'),
              ]),
              SwitchRow(
                'Use my own broker',
                custom,
                (on) => setState(() => custom = on),
              ),
              if (!custom)
                formNote(
                  'Just enter the Wi-Fi and upload. OmniWire runs the broker '
                  'on this computer and gives the board and the app their '
                  'logins. Keep them on the same network as this computer.',
                )
              else
                FormCard('Broker', [
                  formField(
                    'Server',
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
                  formField('Port', port),
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          'Encrypted (MQTTS)',
                          style: TextStyle(color: EnterpriseColors.textBright),
                        ),
                      ),
                      Switch(
                        value: secure,
                        onChanged: (on) => setState(() {
                          secure = on;
                          // Follow the usual port unless another was typed.
                          if (port.text == (on ? '1883' : '8883')) {
                            port.text = on ? '8883' : '1883';
                          }
                        }),
                      ),
                    ],
                  ),
                  if (secure)
                    formField(
                      'CA certificate (the text of ca.crt)',
                      caCertificate,
                      hint: '-----BEGIN CERTIFICATE-----',
                      lines: 5,
                    ),
                  formField('Board username', username, hint: 'board'),
                  formField('Board password', password, hidden: true),
                ]),
              formNote(
                'Passwords are saved unencrypted in the project folder, on the '
                'board and in the app.',
              ),
              Align(
                alignment: Alignment.centerRight,
                child: FilledButton.icon(
                  onPressed: save,
                  icon: const Icon(Icons.save_outlined, size: 18),
                  label: const Text('Save'),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// A setting that is on or off.
class SwitchRow extends StatelessWidget {
  const SwitchRow(this.label, this.value, this.onChanged, {super.key});

  final String label;
  final bool value;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    Theme.of(context);
    return Row(
      children: [
        Expanded(
          child: Text(
            label,
            style: TextStyle(color: EnterpriseColors.textBright),
          ),
        ),
        Switch(value: value, onChanged: onChanged),
      ],
    );
  }
}
