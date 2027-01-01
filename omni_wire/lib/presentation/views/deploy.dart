import 'package:google_fonts/google_fonts.dart';
import 'package:omni_wire/core/services_registeration.dart';
import 'package:omni_wire/core/themeing/themes.dart';
import 'package:omni_wire/domain/entities/export_settings.dart';
import 'package:omni_wire/presentation/viewmodels/export_viewmodel.dart';
import 'package:omni_wire/presentation/views/connection.dart';
import 'package:omni_wire/presentation/widgets/empty_state.dart';
import 'package:omni_wire/presentation/widgets/form_card.dart';
import 'package:state_shell/material.dart';

/// Puts the project's broker on a server.
class Deploy extends StatelessWidget {
  const Deploy({super.key});

  @override
  Widget build(BuildContext context) {
    Theme.of(context); // repaint when the theme changes
    final vm = serviceContainer.get<ExportViewmodel>();
    return Expanded(
      child: ListenableBuilder(
        listenable: vm,
        builder: (context, _) => vm.directory == null
            ? const EmptyState(
                icon: Icons.cloud_off_outlined,
                title: 'No project open',
                hint: 'Create or open a project to export its broker.',
              )
            : ExportForm(key: ValueKey(vm.directory), vm: vm),
      ),
    );
  }
}

class ExportForm extends StatefulWidget {
  const ExportForm({super.key, required this.vm});

  final ExportViewmodel vm;

  @override
  State<ExportForm> createState() => _ExportFormState();
}

class _ExportFormState extends State<ExportForm> {
  late final ExportSettings saved = widget.vm.load();
  late ServerCpu cpu = saved.cpu;
  late CertificateSource certificates = saved.certificates;
  late final host = TextEditingController(text: saved.host);
  late final listen = TextEditingController(text: saved.listen);
  late final mqtts = TextEditingController(text: saved.mqttsPort);
  late final wss = TextEditingController(text: saved.wssPort);
  late final tcp = TextEditingController(text: saved.tcpPort);
  late final ws = TextEditingController(text: saved.wsPort);
  late final days = TextEditingController(text: saved.certificateDays);
  late final certificatePath = TextEditingController(
    text: saved.certificatePath,
  );
  late final keyPath = TextEditingController(text: saved.keyPath);

  @override
  void dispose() {
    for (final field in [
      host,
      listen,
      mqtts,
      wss,
      tcp,
      ws,
      days,
      certificatePath,
      keyPath,
    ]) {
      field.dispose();
    }
    super.dispose();
  }

  ExportSettings get settings => ExportSettings(
    cpu: cpu,
    certificates: certificates,
    host: host.text.trim(),
    listen: listen.text.trim(),
    mqttsPort: mqtts.text.trim(),
    wssPort: wss.text.trim(),
    tcpPort: tcp.text.trim(),
    wsPort: ws.text.trim(),
    certificateDays: days.text.trim(),
    certificatePath: certificatePath.text.trim(),
    keyPath: keyPath.text.trim(),
  );

  Widget choice<T>(
    String label,
    T value,
    List<T> values,
    String Function(T) nameOf,
    void Function(T) onChanged,
  ) => DropdownButtonFormField<T>(
    initialValue: value,
    isExpanded: true,
    dropdownColor: EnterpriseColors.surface,
    decoration: InputDecoration(labelText: label),
    items: [
      for (final item in values)
        DropdownMenuItem(
          value: item,
          child: Text(nameOf(item), overflow: TextOverflow.ellipsis),
        ),
    ],
    onChanged: (chosen) {
      if (chosen != null) setState(() => onChanged(chosen));
    },
  );

  Widget row(Widget first, Widget second) => Row(
    spacing: 12,
    children: [
      Expanded(child: first),
      Expanded(child: second),
    ],
  );

  @override
  Widget build(BuildContext context) {
    Theme.of(context);
    final vm = widget.vm;
    final secure = certificates != CertificateSource.none;
    return SettingsPage(
      children: [
        FormCard(icon: Icons.dns_outlined, 'Server', [
          formNote(
            'Makes a zip that installs this broker on a Linux server. OmniWire '
            'does not connect to the server.',
          ),
          choice(
            'Processor',
            cpu,
            ServerCpu.values,
            (c) => c.label,
            (c) => cpu = c,
          ),
          formField(
            certificates == CertificateSource.omniwire
                ? "Server's name or IP"
                : "Server's name or IP (not needed)",
            host,
            hint: 'mqtt.example.com',
          ),
        ]),
        FormCard(icon: Icons.verified_user_outlined, 'Certificates', [
          choice(
            'Certificates',
            certificates,
            CertificateSource.values,
            (c) => c.label,
            (c) {
              certificates = c;
              // Without encryption these are what is left.
              if (c == CertificateSource.none &&
                  tcp.text.isEmpty &&
                  ws.text.isEmpty) {
                tcp.text = '1883';
                ws.text = '8083';
              }
            },
          ),
          if (certificates == CertificateSource.omniwire) ...[
            formField('Certificate valid for (days)', days),
            formNote(
              "Signed by this project's authority; boards and computers need "
              'its ca.crt. An iPhone refuses more than 825 days.',
            ),
          ],
          if (certificates == CertificateSource.own) ...[
            formField(
              'Certificate chain on the server',
              certificatePath,
              hint: '/etc/letsencrypt/live/example.com/fullchain.pem',
            ),
            formField(
              'Private key on the server',
              keyPath,
              hint: '/etc/letsencrypt/live/example.com/privkey.pem',
            ),
          ],
          if (!secure)
            formNote(
              'Passwords and messages can be read by others on the way. Do not '
              'use this over the internet.',
            ),
        ]),
        FormCard(icon: Icons.tune, 'Ports', [
          formNote('Leave a port empty to turn it off.'),
          if (secure)
            row(
              formField('MQTTS port (board)', mqtts, hint: 'off'),
              formField('Secure WebSocket port (app)', wss, hint: 'off'),
            ),
          row(
            formField('MQTT port (unencrypted)', tcp, hint: 'off'),
            formField('WebSocket port (unencrypted)', ws, hint: 'off'),
          ),
          formField('Listen on (empty: every address)', listen, hint: 'empty'),
        ]),
        Align(
          alignment: Alignment.centerRight,
          child: FilledButton.icon(
            onPressed: vm.busy ? null : () => vm.export(settings),
            icon: const Icon(Icons.folder_zip_outlined, size: 18),
            label: Text(vm.busy ? 'Exporting…' : 'Export zip'),
          ),
        ),
        if (vm.result case final path?)
          FormCard(icon: Icons.check_circle_outline, 'Exported', [
            SelectableText(
              path,
              style: GoogleFonts.jetBrainsMono(
                color: EnterpriseColors.textBright,
                fontSize: 12,
              ),
            ),
            formNote(
              'Copy it to the server, unzip it and run: sudo sh install.sh\n'
              'It holds private data, so delete it once installed.\n'
              'Your board and app still use their old server: set the new one '
              'in Settings → Connection, then upload.',
            ),
          ]),
      ],
    );
  }
}
