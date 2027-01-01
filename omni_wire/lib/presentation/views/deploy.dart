import 'package:google_fonts/google_fonts.dart';
import 'package:omni_wire/core/services_registeration.dart';
import 'package:omni_wire/core/themeing/themes.dart';
import 'package:omni_wire/domain/entities/deploy_target.dart';
import 'package:omni_wire/domain/entities/export_settings.dart';
import 'package:omni_wire/presentation/viewmodels/export_viewmodel.dart';
import 'package:omni_wire/presentation/viewmodels/live_deploy_viewmodel.dart';
import 'package:omni_wire/presentation/views/connection.dart';
import 'package:omni_wire/presentation/widgets/empty_state.dart';
import 'package:omni_wire/presentation/widgets/form_card.dart';
import 'package:omni_wire/services/export/server_files.dart';
import 'package:file_picker/file_picker.dart';
import 'package:state_shell/material.dart';

/// Puts the project's broker on a server.
class Deploy extends StatefulWidget {
  const Deploy({super.key});

  @override
  State<Deploy> createState() => _DeployState();
}

class _DeployState extends State<Deploy> {
  bool live = false;

  @override
  Widget build(BuildContext context) {
    Theme.of(context); // repaint when the theme changes
    final vm = serviceContainer.get<ExportViewmodel>();
    final server = serviceContainer.get<LiveDeployViewmodel>();
    return Expanded(
      child: ListenableBuilder(
        listenable: Listenable.merge([vm, server]),
        builder: (context, _) => vm.directory == null
            ? const EmptyState(
                icon: Icons.cloud_off_outlined,
                title: 'No project open',
                hint: 'Create or open a project to deploy its broker.',
              )
            : Column(
                children: [
                  Padding(
                    padding: const EdgeInsets.only(top: 16),
                    child: SegmentedButton<bool>(
                      segments: const [
                        ButtonSegment(
                          value: false,
                          icon: Icon(Icons.folder_zip_outlined),
                          label: Text('Zip export'),
                        ),
                        ButtonSegment(
                          value: true,
                          icon: Icon(Icons.terminal),
                          label: Text('Live deploy'),
                        ),
                      ],
                      selected: {live},
                      onSelectionChanged: (chosen) =>
                          setState(() => live = chosen.first),
                    ),
                  ),
                  Expanded(
                    child: DeployForm(
                      key: ValueKey((vm.directory, live)),
                      vm: vm,
                      server: server,
                      live: live,
                    ),
                  ),
                ],
              ),
      ),
    );
  }
}

class DeployForm extends StatefulWidget {
  const DeployForm({
    super.key,
    required this.vm,
    required this.server,
    required this.live,
  });

  final ExportViewmodel vm;
  final LiveDeployViewmodel server;

  /// Over SSH, rather than as a zip.
  final bool live;

  @override
  State<DeployForm> createState() => _DeployFormState();
}

class _DeployFormState extends State<DeployForm> {
  late final DeployTarget target = widget.live
      ? widget.server.load()
      : const DeployTarget();
  late final ExportSettings saved = widget.live
      ? target.server
      : widget.vm.load();
  late ServerOs os = saved.os;
  late ServerCpu cpu = saved.cpu;
  late CertificateSource certificates = saved.certificates;

  /// The accepted identity, and the address it was accepted for.
  late String fingerprint = target.fingerprint;
  late String trustedHost = target.host;
  late String trustedPort = target.port;
  late final address = TextEditingController(text: target.host);
  late final sshPort = TextEditingController(text: target.port);
  late final user = TextEditingController(text: target.user);
  late final sshKey = TextEditingController(text: target.keyPath);
  late final password = TextEditingController(
    text: widget.server.secrets.password,
  );
  late final passphrase = TextEditingController(
    text: widget.server.secrets.passphrase,
  );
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
      address,
      sshPort,
      user,
      sshKey,
      password,
      passphrase,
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
    os: os,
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

  DeployTarget get connection {
    final to = DeployTarget(
      host: address.text.trim(),
      port: sshPort.text.trim(),
      user: user.text.trim(),
      keyPath: sshKey.text.trim(),
      server: settings,
    );
    // An accepted identity belongs to one address.
    final same = to.host == trustedHost && to.port == trustedPort;
    return to.trusting(same ? fingerprint : '');
  }

  void perform(DeployAction action) {
    widget.server.secrets = SshSecrets(
      password: password.text,
      passphrase: passphrase.text,
    );
    widget.server.perform(connection, action);
  }

  Future<void> uninstall() async {
    final sure = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Remove the broker?'),
        content: Text(
          'It is stopped and deleted from ${address.text.trim()}, with its '
          'logins and certificate. Your project is not changed.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Remove'),
          ),
        ],
      ),
    );
    if (sure == true && mounted) perform(DeployAction.uninstall);
  }

  Widget connectionCard() => FormCard(icon: Icons.terminal, 'Connection', [
    formNote(
      'Logs in over SSH to install and manage the broker. Passwords are not '
      'saved.',
    ),
    row(
      formField('SSH address', address, hint: '203.0.113.10'),
      formField('SSH port', sshPort),
    ),
    formField('User name', user, hint: 'root'),
    Row(
      spacing: 12,
      children: [
        Expanded(
          child: formField(
            'Private key (empty: use the password)',
            sshKey,
            hint: '/home/me/.ssh/id_ed25519',
          ),
        ),
        TextButton(
          onPressed: () async {
            final picked = await FilePicker.pickFile();
            final path = picked?.path;
            if (path != null && mounted) setState(() => sshKey.text = path);
          },
          child: const Text('Browse'),
        ),
      ],
    ),
    row(
      formField('Password (login and sudo)', password, hidden: true),
      formField('Key passphrase, if any', passphrase, hidden: true),
    ),
    if (fingerprint.isNotEmpty)
      Align(
        alignment: Alignment.centerLeft,
        child: TextButton(
          onPressed: () {
            setState(() => fingerprint = '');
            widget.server.save(connection);
          },
          child: const Text("Forget this server's identity"),
        ),
      ),
  ]);

  Widget mono(String text) => SelectableText(
    text,
    style: GoogleFonts.jetBrainsMono(
      color: EnterpriseColors.textBright,
      fontSize: 12,
    ),
  );

  List<Widget> actions() {
    final server = widget.server;
    final idle = server.busy == null;
    final status = server.status;
    Widget button(String label, IconData icon, VoidCallback onPressed) =>
        OutlinedButton.icon(
          onPressed: idle ? onPressed : null,
          icon: Icon(icon, size: 18),
          label: Text(label),
        );
    return [
      Row(
        mainAxisAlignment: MainAxisAlignment.end,
        spacing: 12,
        children: [
          button(
            server.busy == DeployAction.check ? 'Connecting…' : 'Check status',
            Icons.sync,
            () => perform(DeployAction.check),
          ),
          FilledButton.icon(
            onPressed: idle ? () => perform(DeployAction.deploy) : null,
            icon: const Icon(Icons.rocket_launch_outlined, size: 18),
            label: Text(
              server.busy == DeployAction.deploy ? 'Deploying…' : 'Deploy',
            ),
          ),
        ],
      ),
      formNote(
        'Deploy again to apply changed ports, certificates or logins. A new '
        'address, port or mode also needs Settings → Connection and an upload '
        'to the board. Open these TCP ports in the server\'s firewall: '
        '${ServerFiles(settings).ports.join(', ')}.',
      ),
      if (server.unknownServer case final identity?)
        FormCard(icon: Icons.fingerprint, 'Trust this server?', [
          formNote('First connection. The server identifies itself as:'),
          mono(identity),
          formNote(
            'To compare, run on a Linux or macOS server: ssh-keygen -lf '
            '/etc/ssh/ssh_host_${identity.startsWith('ssh-ed25519')
                ? 'ed25519'
                : identity.startsWith('ecdsa')
                ? 'ecdsa'
                : 'rsa'}_key.pub',
          ),
          Row(
            mainAxisAlignment: MainAxisAlignment.end,
            spacing: 12,
            children: [
              TextButton(onPressed: server.refuse, child: const Text('Cancel')),
              FilledButton(
                onPressed: () async {
                  final trusted = await server.trust();
                  if (trusted != null && mounted) {
                    setState(() {
                      fingerprint = trusted.fingerprint;
                      trustedHost = trusted.host;
                      trustedPort = trusted.port;
                    });
                  }
                },
                child: const Text('Trust and continue'),
              ),
            ],
          ),
        ]),
      if (status != null)
        FormCard(icon: Icons.monitor_heart_outlined, 'Broker on the server', [
          formNote(
            '${switch (status.state) {
              BrokerState.running => 'Running',
              BrokerState.stopped => 'Stopped',
              BrokerState.missing => 'Not installed',
            }} · ${status.system}',
          ),
          if (status.state != BrokerState.missing)
            Wrap(
              spacing: 12,
              runSpacing: 8,
              children: [
                if (status.state == BrokerState.stopped)
                  button(
                    'Start',
                    Icons.play_arrow,
                    () => perform(DeployAction.start),
                  )
                else
                  button('Stop', Icons.stop, () => perform(DeployAction.stop)),
                button(
                  'Restart',
                  Icons.restart_alt,
                  () => perform(DeployAction.restart),
                ),
                button('Remove', Icons.delete_outline, uninstall),
              ],
            ),
          if (status.log.isNotEmpty) mono(status.log),
        ]),
    ];
  }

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
    final live = widget.live;
    return SettingsPage(
      children: [
        if (live) connectionCard(),
        if (!live)
          FormCard(icon: Icons.dns_outlined, 'Server', [
            formNote(
              'Makes a zip that installs this broker on a server. OmniWire '
              'does not connect to it.',
            ),
            choice('System', os, ServerOs.values, (o) => o.label, (o) {
              os = o;
              if (!o.cpus.contains(cpu)) cpu = o.cpus.first;
            }),
            // Keyed: its choices change with the system.
            KeyedSubtree(
              key: ValueKey(os),
              child: choice(
                'Processor',
                cpu,
                os.cpus,
                (c) => c.label,
                (c) => cpu = c,
              ),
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
            formField(
              live
                  ? 'Server address in the certificate (empty: SSH address)'
                  : 'Server address in the certificate (IP or domain)',
              host,
              hint: 'mqtt.example.com',
            ),
            formNote(
              'The address your board and app will connect to. It only goes '
              'into the certificate; it does not change where the broker '
              'listens.',
            ),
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
        if (live) ...actions(),
        if (!live)
          Align(
            alignment: Alignment.centerRight,
            child: FilledButton.icon(
              onPressed: vm.busy ? null : () => vm.export(settings),
              icon: const Icon(Icons.folder_zip_outlined, size: 18),
              label: Text(vm.busy ? 'Exporting…' : 'Export zip'),
            ),
          ),
        if (vm.result case final path? when !live)
          FormCard(icon: Icons.check_circle_outline, 'Exported', [
            SelectableText(
              path,
              style: GoogleFonts.jetBrainsMono(
                color: EnterpriseColors.textBright,
                fontSize: 12,
              ),
            ),
            formNote(
              'Copy it to the server, unzip it and run: ${vm.installCommand}\n'
              'It holds private data, so delete it once installed.\n'
              'Your board and app still use their old server: set the new one '
              'in Settings → Connection, then upload.',
            ),
          ]),
      ],
    );
  }
}
