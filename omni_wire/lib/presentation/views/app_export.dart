import 'package:file_picker/file_picker.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:omni_wire/core/services_registeration.dart';
import 'package:omni_wire/core/themeing/themes.dart';
import 'package:omni_wire/domain/entities/app_export_settings.dart';
import 'package:omni_wire/presentation/viewmodels/app_export_viewmodel.dart';
import 'package:omni_wire/presentation/views/connection.dart';
import 'package:omni_wire/presentation/widgets/empty_state.dart';
import 'package:omni_wire/presentation/widgets/form_card.dart';
import 'package:state_shell/material.dart';

/// Builds the project's app to give to others.
class AppExport extends StatelessWidget {
  const AppExport({super.key});

  @override
  Widget build(BuildContext context) {
    Theme.of(context); // repaint when the theme changes
    final vm = serviceContainer.get<AppExportViewmodel>();
    return Expanded(
      child: ListenableBuilder(
        listenable: vm,
        builder: (context, _) => vm.directory == null
            ? const EmptyState(
                icon: Icons.mobile_off_outlined,
                title: 'No project open',
                hint: 'Create or open a project to export its app.',
              )
            : AppExportForm(key: ValueKey(vm.directory), vm: vm),
      ),
    );
  }
}

class AppExportForm extends StatefulWidget {
  const AppExportForm({super.key, required this.vm});

  final AppExportViewmodel vm;

  @override
  State<AppExportForm> createState() => _AppExportFormState();
}

class _AppExportFormState extends State<AppExportForm> {
  late final AppExportSettings saved = widget.vm.load();
  late final name = TextEditingController(text: saved.name);
  late final appId = TextEditingController(text: saved.appId);
  late final version = TextEditingController(text: saved.version);
  late final number = TextEditingController(text: saved.build);
  late final icon = TextEditingController(text: saved.iconPath);

  @override
  void dispose() {
    for (final field in [name, appId, version, number, icon]) {
      field.dispose();
    }
    super.dispose();
  }

  AppExportSettings get settings => AppExportSettings(
    name: name.text.trim(),
    appId: appId.text.trim(),
    version: version.text.trim(),
    build: number.text.trim(),
    iconPath: icon.text.trim(),
  );

  Widget mono(String text) => SelectableText(
    text,
    style: GoogleFonts.jetBrainsMono(
      color: EnterpriseColors.textBright,
      fontSize: 12,
    ),
  );

  Widget target(AppTarget target) {
    final vm = widget.vm;
    final reason = vm.unavailable(target);
    return Row(
      spacing: 12,
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                target.label,
                style: TextStyle(color: EnterpriseColors.textBright),
              ),
              if (reason != null) formNote(reason),
            ],
          ),
        ),
        OutlinedButton.icon(
          onPressed: reason != null || vm.busy
              ? null
              : () => vm.export(settings, target),
          icon: const Icon(Icons.ios_share, size: 18),
          label: Text(vm.building == target ? 'Building…' : 'Export'),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    Theme.of(context);
    final vm = widget.vm;
    return SettingsPage(
      children: [
        FormCard(icon: Icons.badge_outlined, 'App', [
          formField('Name', name),
          formField('App ID', appId, hint: 'com.yourname.home'),
          Row(
            spacing: 12,
            children: [
              Expanded(child: formField('Version', version, hint: '1.0.0')),
              Expanded(child: formField('Build number', number, hint: '1')),
            ],
          ),
          Row(
            spacing: 12,
            children: [
              Expanded(
                child: formField(
                  'Icon: a square PNG (empty: Flutter\'s)',
                  icon,
                ),
              ),
              TextButton(
                onPressed: () async {
                  final path = (await FilePicker.pickFile())?.path;
                  if (path != null && mounted) {
                    setState(() => icon.text = path);
                  }
                },
                child: const Text('Browse'),
              ),
            ],
          ),
        ]),
        FormCard(icon: Icons.ios_share, 'Export', [
          formNote(
            'The broker login is never included: whoever opens the app types '
            'the broker address and a login.',
          ),
          for (final each in AppTarget.values) target(each),
          formNote(
            'Android apps are signed with a key in the project\'s signing/ '
            'folder. Back it up: without it a phone accepts no update.',
          ),
          if (vm.busy) const LinearProgressIndicator(),
          if (vm.log.isNotEmpty) mono(vm.log.join('\n')),
        ]),
        if (vm.result case final path?)
          FormCard(icon: Icons.check_circle_outline, 'Exported', [
            mono(path),
            formNote(
              path.endsWith('.apk')
                  ? 'Copy it to a phone and open it; the phone asks you to '
                        'allow installing from there.'
                  : path.endsWith('.zip')
                  ? 'Unzip it onto a web server, at the root of the site. A '
                        'page served over https can only reach a wss:// '
                        'address, and a browser must trust the broker\'s '
                        'certificate itself.'
                  : 'Unpack it and run the program inside. It needs GTK 3, as '
                        'most Linux desktops have.',
            ),
          ]),
      ],
    );
  }
}
