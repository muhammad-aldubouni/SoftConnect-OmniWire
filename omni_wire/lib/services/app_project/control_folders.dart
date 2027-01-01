import 'dart:convert';
import 'dart:io';

/// The layout of `lib/controls`: one folder per kind of control.

/// The controls OmniWire comes with. They are not edited in the IDE, so an
/// update writes over them without asking.
const builtInControls = {
  'switch', 'slider', 'button', 'stepper', 'choice', 'hold', //
};

List<Directory> controlFolders(String directory) {
  final controls = Directory('$directory/lib/controls');
  if (!controls.existsSync()) return [];
  return controls.listSync().whereType<Directory>().toList()
    ..sort((a, b) => a.path.compareTo(b.path));
}

String folderName(Directory folder) =>
    folder.uri.pathSegments.lastWhere((part) => part.isNotEmpty);

/// Every kind of control in [directory], as its control.json describes it.
List<Map<String, dynamic>> readControls(String directory) {
  final kinds = <Map<String, dynamic>>[];
  for (final folder in controlFolders(directory)) {
    final file = File('${folder.path}/control.json');
    if (!file.existsSync()) continue;
    final name = folderName(folder);
    final Map<String, dynamic> kind;
    try {
      kind = jsonDecode(file.readAsStringSync()) as Map<String, dynamic>;
    } on FormatException catch (error) {
      throw FormatException('$name/control.json: ${error.message}');
    }
    // The name goes into Dart and C++ names, and topics.
    if (kind['name'] != name || !RegExp(r'^[a-z][a-z_]*$').hasMatch(name)) {
      throw FormatException(
        '$name/control.json: "name" must be the folder\'s name, in small '
        'letters and underscores.',
      );
    }
    kinds.add(kind);
  }
  int order(Map<String, dynamic> kind) => kind['order'] as int? ?? 1000;
  return kinds..sort((a, b) => order(a).compareTo(order(b)));
}

/// `lib/controls/registry.dart` for the control folders named [kinds].
String controlRegistry(List<String> kinds) => [
  '// Written by OmniWire from the folders beside this file. Do not edit.',
  "import 'package:state_shell/material.dart';",
  "import '../mqtt/broker_connection.dart';",
  "import '../screen.dart';",
  for (final kind in kinds) "import '$kind/control.dart' as c_$kind;",
  '',
  '/// Each kind of control and the widget that draws it.',
  'final Map<String, Widget Function(Control, BrokerConnection)> '
      'controlViews = {',
  for (final kind in kinds) "  '$kind': c_$kind.ControlView.new,",
  '};',
  '',
].join('\n');

/// The registry for the folders [directory] has now.
String registryOf(String directory) => controlRegistry([
  for (final folder in controlFolders(directory))
    if (File('${folder.path}/control.dart').existsSync()) folderName(folder),
]);

/// The Dart package name of the app in [directory].
String dartPackage(String directory) => RegExp(
  r'^name:\s*(\S+)',
  multiLine: true,
).firstMatch(File('$directory/pubspec.yaml').readAsStringSync())![1]!;

/// Writes [text] to [path], unless it already says that: a rewrite would
/// restart a preview for nothing.
void writeIfChanged(String path, String text) {
  final file = File(path);
  if (file.existsSync() && file.readAsStringSync() == text) return;
  file
    ..parent.createSync(recursive: true)
    ..writeAsStringSync(text);
}
