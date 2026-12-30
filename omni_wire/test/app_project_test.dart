import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:omni_wire/services/app_previewer/app_preview_project_config.dart';
import 'package:omni_wire/services/app_project/app_project_service_imp.dart';

void main() {
  test('project names become package names', () {
    const name = AppProjectServiceImp.packageName;
    expect(name('My Home-2'), 'my_home_2');
    expect(name('2nd floor'), 'app_2nd_floor');
    expect(name('class'), 'app_class');
    expect(name('بيتي'), 'app');
  });

  // Runs the real `flutter create` on the real template.
  test('a project gets its own app once', () async {
    final root = Directory.systemTemp.createTempSync('omniwire');
    addTearDown(() => root.deleteSync(recursive: true));
    final project = Directory('${root.path}/My Home')..createSync();
    final service = AppProjectServiceImp(AppPreviewProjectConfig());

    final created = await service.ensureApp(project.path);
    expect(created.errorMessage, '');
    final app = created.data!;
    expect(app, '${project.path}/my_home');
    String read(String file) => File('$app/$file').readAsStringSync();
    expect(read('pubspec.yaml'), contains('name: my_home\n'));
    expect(read('lib/main.dart'), contains('package:my_home/theme/theme.dart'));
    expect(File('$app/web/index.html').existsSync(), isTrue);
    expect(read('assets/screen.json'), contains('"device":"my_home"'));
    expect(File('$app/assets/control_types.json').existsSync(), isTrue);
    expect(
      read('android/app/src/main/AndroidManifest.xml'),
      contains('android.permission.INTERNET'),
    );
    expect(project.listSync(), hasLength(1));

    File('$app/lib/main.dart').writeAsStringSync('// mine');
    expect((await service.ensureApp(project.path)).data, app);
    expect(read('lib/main.dart'), '// mine');

    final renamed = project.renameSync('${root.path}/House');
    expect(
      (await service.ensureApp(renamed.path)).data,
      '${renamed.path}/my_home',
    );
  });
}
