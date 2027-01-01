import 'dart:io';

/// Gives a hand-made app the template's list of controls: their settings, not
/// the widgets.
void copyControlLists(String app) {
  Directory('$app/assets').createSync(recursive: true);
  File('../app_template/assets/control_types.json')
      .copySync('$app/assets/control_types.json');
  for (final folder in Directory('../app_template/lib/controls').listSync()) {
    final list = File('${folder.path}/control.json');
    if (!list.existsSync()) continue;
    final name = folder.uri.pathSegments.lastWhere((part) => part.isNotEmpty);
    Directory('$app/lib/controls/$name').createSync(recursive: true);
    list.copySync('$app/lib/controls/$name/control.json');
  }
}
