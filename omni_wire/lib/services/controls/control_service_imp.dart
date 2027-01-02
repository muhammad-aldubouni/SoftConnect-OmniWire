import 'dart:convert';
import 'dart:io';

import 'package:omni_wire/services/boards/boards_service_imp.dart';
import 'package:omni_wire/domain/entities/app_controls.dart';
import 'package:omni_wire/domain/entities/code_block.dart';
import 'package:omni_wire/domain/entities/condition_group.dart';
import 'package:omni_wire/domain/entities/connection_settings.dart';
import 'package:omni_wire/domain/entities/control_definition.dart';
import 'package:omni_wire/domain/entities/project.dart';
import 'package:omni_wire/domain/entities/result.dart';
import 'package:omni_wire/domain/entities/room.dart';
import 'package:omni_wire/domain/entities/selection.dart';
import 'package:omni_wire/domain/entities/workflow.dart';
import 'package:omni_wire/domain/models/code_block_model.dart';
import 'package:omni_wire/services/app_previewer/app_preview_project_config.dart';
import 'package:omni_wire/services/app_project/app_project_service.dart';
import 'package:omni_wire/services/app_project/control_folders.dart';
import 'package:omni_wire/services/code_generator/code_generator_service.dart';
import 'package:omni_wire/services/controls/control_service.dart';
import 'package:omni_wire/services/firmware/firmware_service.dart';
import 'package:omni_wire/services/toolchain/toolchain.dart';

class ControlServiceImp implements ControlService {
  ControlServiceImp(this.config, this.apps, this.generator, this.firmware);

  final AppPreviewProjectConfig config;
  final AppProjectService apps;
  final CodeGeneratorService generator;
  final FirmwareService firmware;

  /// The preview's entry point in the workshop.
  static const previewTarget = 'lib/control_preview.dart';

  String get _template => config.resolveProjectDirectory().path;

  /// Beside the template, so that drafts survive.
  Directory get _root =>
      Directory('${Directory(_template).parent.path}/control_workshop');

  String get _workshop =>
      apps.findApp(_root.path) ?? (throw StateError('No workshop yet.'));

  String _folder(String directory, String name) =>
      '$directory/lib/controls/$name';

  /// Copies a Dart file between two apps, renaming the package it imports.
  void _copy(File file, String from, String to, String target) =>
      writeIfChanged(
        target,
        file.readAsStringSync().replaceAll(
          'package:${dartPackage(from)}/',
          'package:${dartPackage(to)}/',
        ),
      );

  void _copyFolder(String from, String to, String name) {
    for (final file in Directory(
      _folder(from, name),
    ).listSync(recursive: true).whereType<File>()) {
      _copy(file, from, to, '$to${file.path.substring(from.length)}');
    }
  }

  @override
  Future<Result<String>> prepare() async {
    try {
      final fresh = !_root.existsSync() || apps.findApp(_root.path) == null;
      _root.createSync(recursive: true);
      final made = await apps.ensureApp(_root.path);
      if (made.error) return Result(null, true, made.errorMessage);
      final workshop = made.data!;
      // Only drafts live here: a published control is copied in when opened.
      if (fresh) {
        for (final folder in controlFolders(workshop)) {
          if (!builtInControls.contains(folderName(folder))) {
            folder.deleteSync(recursive: true);
          }
        }
      }
      // The rest of the app follows the template.
      final own = '$_template/lib/controls/';
      for (final file in Directory(
        '$_template/lib',
      ).listSync(recursive: true).whereType<File>()) {
        if (file.path.startsWith(own)) {
          final inside = file.path.substring(own.length);
          if (inside == 'registry.dart') continue;
          if (inside.contains('/') &&
              !builtInControls.contains(inside.split('/').first)) {
            continue;
          }
        }
        _copy(
          file,
          _template,
          workshop,
          '$workshop${file.path.substring(_template.length)}',
        );
      }
      writeIfChanged(
        '$workshop/pubspec.yaml',
        File('$_template/pubspec.yaml').readAsStringSync().replaceFirst(
          RegExp(r'^name:\s*\S+', multiLine: true),
          'name: ${dartPackage(workshop)}',
        ),
      );
      // Lists the built-ins only, so that an unfinished draft is on its own.
      writeIfChanged(
        '$workshop/lib/controls/registry.dart',
        controlRegistry([...builtInControls]..sort()),
      );
      return Result(workshop, false, '');
    } catch (error) {
      return Result(null, true, 'Could not open the workshop: $error');
    }
  }

  @override
  Result<List<ControlInfo>> list() {
    try {
      final published = [
        for (final kind in readControls(_template)) kind['name'] as String,
      ];
      final drafts = [
        for (final folder in controlFolders(_workshop))
          if (!builtInControls.contains(folderName(folder))) folderName(folder),
      ];
      ControlStatus status(String name) {
        if (builtInControls.contains(name)) return ControlStatus.builtIn;
        if (!published.contains(name)) return ControlStatus.draft;
        return drafts.contains(name) && _differs(name)
            ? ControlStatus.changed
            : ControlStatus.published;
      }

      return Result(
        [
          for (final name in {...published, ...drafts})
            ControlInfo(name, status(name)),
        ],
        false,
        '',
      );
    } catch (error) {
      return Result(null, true, 'Could not list the controls: $error');
    }
  }

  bool _differs(String name) {
    final workshop = _workshop;
    final from = 'package:${dartPackage(workshop)}/';
    final to = 'package:${dartPackage(_template)}/';
    return Directory(
      _folder(workshop, name),
    ).listSync(recursive: true).whereType<File>().any((file) {
      final other = File('$_template${file.path.substring(workshop.length)}');
      return !other.existsSync() ||
          other.readAsStringSync() !=
              file.readAsStringSync().replaceAll(from, to);
    });
  }

  @override
  Result<String> create(String title, String base) {
    try {
      final name = title
          .trim()
          .toLowerCase()
          .replaceAll(RegExp(r'[^a-z0-9]+'), '_')
          .replaceAll(RegExp(r'^_|_$'), '');
      // A digit would be taken for the number in `dimmer_2`.
      if (!RegExp(r'^[a-z][a-z_]*$').hasMatch(name)) {
        return const Result(null, true, 'Use a name made of letters.');
      }
      final workshop = _workshop;
      if (name == 'app' ||
          builtInControls.contains(name) ||
          Directory(_folder(workshop, name)).existsSync() ||
          Directory(_folder(_template, name)).existsSync()) {
        return Result(null, true, 'There is already a "$name".');
      }
      final from = Directory(_folder(workshop, base)).existsSync()
          ? workshop
          : _template;
      for (final file in Directory(
        _folder(from, base),
      ).listSync(recursive: true).whereType<File>()) {
        _copy(
          file,
          from,
          workshop,
          '${_folder(workshop, name)}'
          '${file.path.substring(_folder(from, base).length)}',
        );
      }
      final json = _json(workshop, name)
        ..['name'] = name
        ..remove('order');
      for (final setting in json['selections'] as List) {
        if (setting['replace'] == 'label') setting['value'] = title.trim();
      }
      _write(workshop, name, json);
      return Result(name, false, '');
    } catch (error) {
      return Result(null, true, 'Could not make the control: $error');
    }
  }

  Map<String, dynamic> _json(String directory, String name) {
    try {
      return jsonDecode(
        File('${_folder(directory, name)}/control.json').readAsStringSync(),
      ) as Map<String, dynamic>;
    } on FormatException catch (error) {
      throw FormatException('$name/control.json: ${error.message}');
    }
  }

  void _write(String directory, String name, Map<String, dynamic> json) =>
      writeIfChanged(
        '${_folder(directory, name)}/control.json',
        '${const JsonEncoder.withIndent('  ').convert(json)}\n',
      );

  /// Where [name] is edited or read from, opening a draft if it needs one.
  String _home(String name) {
    if (builtInControls.contains(name)) return _template;
    final workshop = _workshop;
    if (!Directory(_folder(workshop, name)).existsSync()) {
      _copyFolder(_template, workshop, name);
    }
    return workshop;
  }

  @override
  Result<ControlDefinition> load(String name) {
    try {
      final json = _json(_home(name), name);
      return Result(
        ControlDefinition(
          name,
          [
            for (final setting in json['selections'] as List? ?? [])
              _setting(setting as Map<String, dynamic>),
          ],
          [
            for (final trigger in json['triggers'] as List? ?? [])
              _trigger(trigger as Map<String, dynamic>),
          ],
        ),
        false,
        '',
      );
    } catch (error) {
      return Result(null, true, 'Could not open the control: $error');
    }
  }

  static ControlSetting _setting(Map<String, dynamic> json) {
    final range = json['range'] as String?;
    final numbers = range != null && range.contains(':');
    final key = json['replace'] as String;
    return ControlSetting(
      label: json['name'] as String,
      key: key,
      kind: json['input_type'] == 'text'
          ? SettingKind.text
          : numbers
          ? SettingKind.number
          : key == 'icon'
          ? SettingKind.icon
          : SettingKind.list,
      value: json['value'] as String? ?? '',
      min: numbers ? range.split(':').first : '0',
      max: numbers ? range.split(':').last : '100',
      items: [
        for (final item in json['items'] as List? ?? [])
          (item[0] as String, item[1] as String),
      ],
    );
  }

  static Map<String, dynamic> _settingJson(ControlSetting setting) => {
    'name': setting.label,
    'replace': setting.key,
    'input_type': setting.kind == SettingKind.text ? 'text' : 'range',
    'range': switch (setting.kind) {
      SettingKind.text => null,
      SettingKind.number => '${setting.min}:${setting.max}',
      _ => 'selection',
    },
    'items': [
      for (final (value, shown) in setting.items) [value, shown],
    ],
    'value': setting.value,
  };

  static final _condition = RegExp(r'^if \((.*)\) \{$');

  static ControlTrigger _trigger(Map<String, dynamic> json) {
    final name = (json['name'] as String).replaceFirst('<id> ', '');
    final code = (json['code'] as List).cast<String>();
    final selections = json['selections'] as List? ?? [];
    final match = code.length == 3 ? _condition.firstMatch(code.first) : null;
    final level =
        selections.length == 1 && selections.single['replace'] == r'$level';
    final plain =
        match != null &&
        code[1] == '\t<code_block>' &&
        code[2] == '}' &&
        (selections.isEmpty || level);
    return ControlTrigger(
      name: name,
      condition: plain ? match[1]! : '',
      needsValue: level,
      custom: plain ? null : json,
    );
  }

  static Map<String, dynamic> _triggerJson(ControlTrigger trigger) =>
      trigger.custom ??
      {
        'name': '<id> ${trigger.name.trim()}',
        'code': ['if (${trigger.condition.trim()}) {', '\t<code_block>', '}'],
        'selections': [
          if (trigger.needsValue)
            {
              'name': 'Value',
              'replace': r'$level',
              'input_type': 'range',
              'range': '-100000:100000',
              'items': <Object>[],
              'value': '',
            },
        ],
      };

  @override
  Result<bool> save(ControlDefinition control) {
    try {
      if (builtInControls.contains(control.name)) {
        return const Result(false, true, 'Built-in controls are not edited.');
      }
      final workshop = _home(control.name);
      // Read again: the file may have been edited beside the IDE.
      final json = _json(workshop, control.name)
        ..['selections'] = [
          for (final setting in control.settings) _settingJson(setting),
        ]
        ..['triggers'] = [
          for (final trigger in control.triggers) _triggerJson(trigger),
        ];
      _write(workshop, control.name, json);
      return const Result(true, false, '');
    } catch (error) {
      return Result(false, true, 'Could not save the control: $error');
    }
  }

  @override
  String codeFile(String name) => '${_folder(_workshop, name)}/control.dart';

  /// Each setting's default, as the app receives them.
  Map<String, String> _defaults(String directory, String name) => {
    'id': '${name}_1',
    'type': name,
    for (final setting in _json(directory, name)['selections'] as List? ?? [])
      setting['replace'] as String: setting['value'] as String? ?? '',
  };

  @override
  Result<bool> preview(String name) {
    try {
      final workshop = _workshop;
      // A built-in is shown from the workshop's copy of the template's.
      final home = builtInControls.contains(name) ? workshop : _home(name);
      final package = dartPackage(workshop);
      // `$` would start an interpolation in the Dart string.
      final settings = jsonEncode(_defaults(home, name))
          .replaceAll(r'$', r'\$');
      writeIfChanged('$workshop/$previewTarget', '''
// Written by OmniWire to preview one control. Do not edit.
import 'package:state_shell/material.dart';
import 'package:$package/controls/$name/control.dart' as control;
import 'package:$package/mqtt/broker_connection.dart';
import 'package:$package/screen.dart';
import 'package:$package/theme/theme.dart';

/// Typed, so that a renamed widget is reported here.
const Widget Function(Control, BrokerConnection) view = control.ControlView.new;

void main() => runApp(
  MaterialApp(
    debugShowCheckedModeBanner: false,
    theme: GradientHomeTheme.lightTheme,
    darkTheme: GradientHomeTheme.darkTheme,
    home: const Preview(),
  ),
);

/// Always online, and keeps what is sent instead of sending it.
class _Broker extends BrokerConnection {
  _Broker() : super('preview') {
    status = BrokerStatus.online;
  }

  final sent = <String>[];

  @override
  void send(String id, String value, {required bool retain}) {
    values[id] = value;
    sent.insert(0, retain ? value : '\$value  (not kept)');
    if (sent.length > 6) sent.removeLast();
    notifyListeners();
  }
}

class Preview extends StatefulWidget {
  const Preview({super.key});

  @override
  State<Preview> createState() => _PreviewState();
}

class _PreviewState extends State<Preview> {
  final _broker = _Broker();

  @override
  Widget build(BuildContext context) {
    // Inside build, so that a hot reload picks up new values.
    const settings = <String, String>$settings;
    final item = Control(settings);
    return Scaffold(
      backgroundColor: GradientHomeTheme.getBg(context),
      body: ListenableBuilder(
        listenable: _broker,
        builder: (context, _) => ListView(
          padding: const EdgeInsets.all(16),
          children: [
            for (final (title, width) in const [
              ('Wide', double.infinity),
              ('Compact', 190.0),
            ]) ...[
              Text(title),
              const SizedBox(height: 6),
              Align(
                alignment: Alignment.centerLeft,
                child: SizedBox(
                  width: width,
                  height: 200,
                  child: view(item, _broker),
                ),
              ),
              const SizedBox(height: 16),
            ],
            const Text('Sent'),
            for (final value in _broker.sent) Text(value),
          ],
        ),
      ),
    );
  }
}
''');
      return const Result(true, false, '');
    } catch (error) {
      return Result(false, true, 'Could not preview it: $error');
    }
  }

  /// What is wrong with the settings and triggers as written.
  List<String> _mistakes(Map<String, dynamic> json) {
    final problems = <String>[];
    final keys = [
      for (final setting in json['selections'] as List? ?? [])
        setting['replace'] as String,
    ];
    if (!keys.contains('label')) problems.add('A "label" setting is needed.');
    for (final key in keys.toSet()) {
      if (!RegExp(r'^\w+$').hasMatch(key)) {
        problems.add('Setting "$key": use letters and digits.');
      } else if (key == 'id' || key == 'type') {
        problems.add('Setting "$key": that name is taken by the app.');
      } else if (keys.where((other) => other == key).length > 1) {
        problems.add('Two settings are called "$key".');
      }
    }
    for (final trigger in json['triggers'] as List? ?? []) {
      final name = (trigger['name'] as String).replaceFirst('<id>', '').trim();
      final code = (trigger['code'] as List).join('\n');
      if (name.isEmpty) problems.add('A trigger has no name.');
      if (code.startsWith('if () {')) {
        problems.add('Trigger "$name" has no condition.');
      }
      for (final match in RegExp(
        r'@<id>\.(\w+)@|\{(\w+)\}',
      ).allMatches('${trigger['name']}\n$code')) {
        final key = match[1] ?? match[2]!;
        if (!keys.contains(key)) {
          problems.add('Trigger "$name" uses "$key", which is not a setting.');
        }
      }
    }
    return problems;
  }

  /// A sketch that waits for each of the control's triggers.
  Future<List<String>> _compile(String workshop, String name) async {
    // Only this control's: a mistake in another draft is not its problem.
    final triggers = [
      for (final trigger in _json(workshop, name)['triggers'] as List? ?? [])
        CodeBlockModel.fromJson(trigger as Map<String, dynamic>).toEntity(),
    ];
    if (triggers.isEmpty) return [];
    final control = CodeBlock(
      name: '${name}_1',
      code: [],
      selections: [
        for (final MapEntry(:key, :value) in _defaults(workshop, name).entries)
          Selection(
            name: key,
            replace: key,
            inputType: 'text',
            range: null,
            items: const [],
            // An empty one would leave its triggers out of the check.
            value: value.isEmpty ? '1' : value,
          ),
      ],
    );
    final project = Project(
      name: 'check',
      path: '/check',
      board: BoardsServiceImp.instance.byName('esp32'),
      components: [],
      workflows: [],
      controls: [],
      sections: [
        Room('check', [control]),
      ],
    );
    for (final trigger in controlTriggers(project, {name: triggers})) {
      final block = trigger.getCopy('');
      for (final selection in block.selections) {
        selection.value = '1';
      }
      project.workflows.add(
        Workflow(
          name: trigger.name,
          conditions: ConditionGroup(conditions: [block]),
          actions: [
            CodeBlock(name: 'none', code: [';'], selections: []),
          ],
        ),
      );
    }
    final header = generator.connectionHeader(
      const ConnectionSettings(
        wifiName: 'check',
        host: '192.168.1.10',
        username: 'check',
        password: 'check',
      ),
      'check',
    );
    if (header.error) return [header.errorMessage];
    final work = Directory.systemTemp.createTempSync('omni-check-');
    try {
      final log = <String>[];
      final built = await firmware.build(
        project,
        work.path,
        connectionHeader: header.data,
        onLog: log.add,
      );
      if (!built.error) return [];
      return [
        'The triggers do not compile for the ESP32.',
        ...log.where((line) => line.contains('error')).take(6),
        built.errorMessage,
      ];
    } finally {
      work.deleteSync(recursive: true);
    }
  }

  @override
  Future<Result<List<String>>> check(String name) async {
    try {
      final workshop = _home(name);
      final mistakes = _mistakes(_json(workshop, name));
      if (mistakes.isNotEmpty) return Result(mistakes, false, '');
      final shown = preview(name);
      if (shown.error) return Result(null, true, shown.errorMessage);

      final tools = Toolchain.instance;
      final flutter = tools.require(config.flutterExecutable);
      Future<ProcessResult> run(List<String> arguments) => Process.run(
        flutter,
        arguments,
        workingDirectory: workshop,
        environment: tools.environment,
        runInShell: Platform.isWindows,
      );
      final got = await run(['pub', 'get']);
      if (got.exitCode != 0) return Result(null, true, '${got.stderr}');
      final analyzed = await run([
        'analyze',
        '--no-fatal-infos',
        '--no-fatal-warnings',
        'lib/controls/$name',
        previewTarget,
      ]);
      if (analyzed.exitCode != 0) {
        final errors = '${analyzed.stdout}\n${analyzed.stderr}'
            .split('\n')
            .where((line) => line.contains('error'))
            .take(8)
            .map((line) => line.trim())
            .toList();
        return Result(
          errors.isEmpty ? ['The code does not analyze.'] : errors,
          false,
          '',
        );
      }
      return Result(await _compile(workshop, name), false, '');
    } catch (error) {
      return Result(null, true, 'Could not check the control: $error');
    }
  }

  @override
  Future<Result<List<String>>> publish(String name) async {
    if (builtInControls.contains(name)) {
      return const Result(null, true, 'Built-in controls are not edited.');
    }
    final checked = await check(name);
    if (checked.error || checked.data!.isNotEmpty) return checked;
    try {
      final workshop = _workshop;
      final json = _json(workshop, name);
      if (json['order'] == null) {
        json['order'] =
            readControls(_template).fold<int>(0, (highest, kind) {
              final order = kind['order'] as int? ?? 0;
              return order > highest ? order : highest;
            }) +
            1;
        _write(workshop, name, json);
      }
      _copyFolder(workshop, _template, name);
      writeIfChanged(
        '$_template/lib/controls/registry.dart',
        registryOf(_template),
      );
      return const Result([], false, '');
    } catch (error) {
      return Result(null, true, 'Could not publish the control: $error');
    }
  }
}
