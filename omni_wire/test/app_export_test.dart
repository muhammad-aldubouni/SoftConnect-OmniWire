import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:omni_wire/domain/entities/app_export_settings.dart';
import 'package:omni_wire/services/app_export/app_export_service_imp.dart';
import 'package:omni_wire/services/app_previewer/app_preview_project_config.dart';
import 'package:omni_wire/services/app_project/app_project_service_imp.dart';
import 'package:omni_wire/services/toolchain/android_tools.dart';
import 'package:omni_wire/services/toolchain/host.dart';
import 'package:omni_wire/services/toolchain/toolchain.dart';
import 'package:omni_wire/services/toolchain/toolchain_service_imp.dart';

void main() {
  late Directory project;
  late String app;
  final apps = AppProjectServiceImp(AppPreviewProjectConfig());

  /// The parts of an app made by `flutter create` that an export touches.
  setUp(() {
    project = Directory.systemTemp.createTempSync('omni-export-test-');
    app = '${project.path}/home';
    for (final MapEntry(:key, :value) in {
      'home/pubspec.yaml': 'name: home\n',
      'home/assets/screen.json': jsonEncode({
        'device': 'home',
        'login': {'address': 'ws://10.0.0.1:8083', 'password': 'SECRET'},
        'rooms': <Object>[],
      }),
      'home/build/old.txt': 'SECRET',
      'home/linux/CMakeLists.txt':
          'set(BINARY_NAME "home")\nset(APPLICATION_ID "com.example.home")\n',
      'home/linux/runner/my_application.cc':
          'gtk_header_bar_set_title(header_bar, "home");\n'
          'gtk_window_set_title(window, "home");\n',
      'home/lib/mqtt/client_io.dart':
          "import 'x.dart';\nMqttClient createClient(a, b, c) =>\n"
          '    MqttServerClient.withPort(a, b, c);\n',
      'broker/certs/ca.crt': '-----BEGIN CERTIFICATE-----\nAB\n',
      'broker/certs/ca.key': '-----BEGIN PRIVATE KEY-----\nKEY\n',
    }.entries) {
      File('${project.path}/$key')
        ..parent.createSync(recursive: true)
        ..writeAsStringSync(value);
    }
  });

  tearDown(() => project.deleteSync(recursive: true));

  Map<String, String> contents(String folder) => {
    for (final file in Directory(
      folder,
    ).listSync(recursive: true).whereType<File>())
      file.path: file.readAsStringSync(),
  };

  test('builds a copy with no login, and leaves the app alone', () async {
    final before = contents(app);
    var seen = <String, String>{};
    final service = AppExportServiceImp(
      apps,
      run: (arguments, folder, onLog) async {
        seen = {
          for (final MapEntry(:key, :value) in contents(folder).entries)
            key.substring(folder.length + 1): value,
        };
        Directory('$folder/build/linux/x64/release/bundle')
            .createSync(recursive: true);
        return 0;
      },
    );
    final made = await service.export(
      project.path,
      [],
      null,
      const AppExportSettings(name: "Ali's Home", appId: 'com.ali.home'),
      AppTarget.linux,
      project.path,
      onLog: (_) {},
    );

    expect(made.errorMessage, '');
    expect(made.data, endsWith('ali_s_home-1.0.0-linux-x64.tar.gz'));
    expect(File(made.data!).existsSync(), isTrue);
    expect(seen.values.join(), isNot(contains('SECRET')));
    expect(seen.values.join(), isNot(contains('PRIVATE KEY')));
    expect(jsonDecode(seen['assets/screen.json']!)['device'], 'home');
    expect(seen['linux/CMakeLists.txt'], contains('"com.ali.home"'));
    expect(
      seen['linux/runner/my_application.cc'],
      stringContainsInOrder(['"Ali\'s Home"', '"Ali\'s Home"']),
    );
    expect(seen['lib/mqtt/client_io.dart'], contains('BEGIN CERTIFICATE'));
    expect(contents(app), before);
  }, testOn: 'linux');

  test('signs an Android app with one key per project', () async {
    for (final MapEntry(:key, :value) in {
      'tools/flutter/x': '',
      'tools/android/.omniwire-ready': '',
      'home/android/app/build.gradle.kts':
          'android {\n    defaultConfig {\n        applicationId = "a.b"\n'
          '    }\n    buildTypes {\n        release {\n'
          '            signingConfig = signingConfigs.getByName("debug")\n'
          '        }\n    }\n}\n',
      'home/android/app/src/main/AndroidManifest.xml':
          '<manifest>\n    <application android:label="home">',
      'tools/android/jdk/bin/keytool':
          '#!/bin/sh\nwhile [ "\$1" != -keystore ]; do shift; done\n'
          'echo key > "\$2"\n',
    }.entries) {
      File('${project.path}/$key')
        ..parent.createSync(recursive: true)
        ..writeAsStringSync(value);
    }
    Process.runSync('chmod', [
      '+x',
      '${project.path}/tools/android/jdk/bin/keytool',
    ]);
    var gradle = '';
    var manifest = '';
    final service = AppExportServiceImp(
      apps,
      toolchain: Toolchain('${project.path}/tools'),
      run: (arguments, folder, onLog) async {
        gradle = File('$folder/android/app/build.gradle.kts')
            .readAsStringSync();
        manifest = File('$folder/android/app/src/main/AndroidManifest.xml')
            .readAsStringSync();
        File('$folder/build/app/outputs/flutter-apk/app-release.apk')
            .createSync(recursive: true);
        return 0;
      },
    );
    Future<void> export() async {
      final made = await service.export(
        project.path,
        [],
        null,
        const AppExportSettings(name: 'Home', appId: 'com.ali.home'),
        AppTarget.android,
        project.path,
        onLog: (_) {},
      );
      expect(made.errorMessage, '');
    }

    await export();
    final password = File('${project.path}/signing/password')
        .readAsStringSync();
    await export();

    expect(
      File('${project.path}/signing/password').readAsStringSync(),
      password,
    );
    expect(
      File('${project.path}/signing/.gitignore').readAsStringSync(),
      '*\n',
    );
    expect(gradle, contains('applicationId = "com.ali.home"'));
    expect(gradle, contains('getByName("app")'));
    expect(gradle, isNot(contains(password)));
    expect(manifest, contains('android.permission.INTERNET'));
    expect(manifest, contains('android:label="Home"'));
  }, testOn: 'linux');

  test('unpacks a download only when its checksum matches', () async {
    final source = '${project.path}/dl/jdk-17/bin';
    File('$source/java')
      ..createSync(recursive: true)
      ..writeAsStringSync('java');
    final tar = '${project.path}/jdk.tar.gz';
    Process.runSync('tar', ['-czf', tar, '-C', '${project.path}/dl', 'jdk-17']);
    final server = await HttpServer.bind('127.0.0.1', 0);
    addTearDown(server.close);
    server.listen((request) async {
      expect(request.headers.value('accept-encoding'), 'identity');
      request.response.contentLength = File(tar).lengthSync();
      await request.response.addStream(File(tar).openRead());
      await request.response.close();
    });
    final tools = ToolchainServiceImp(
      toolchain: Toolchain('${project.path}/tools'),
    );
    Future<void> fetch(String checksum) => tools.fetchAndroid(
      (
        version: '17',
        url: Uri.parse('http://127.0.0.1:${server.port}/jdk.tar.gz'),
        checksum: checksum,
        sha256: true,
      ),
      '${project.path}/tools/android/jdk',
      'Java',
      (_) {},
    );

    await expectLater(fetch('wrong'), throwsStateError);
    final java = File('${project.path}/tools/android/jdk/bin/java');
    expect(java.existsSync(), isFalse);
    await fetch('${sha256.convert(File(tar).readAsBytesSync())}');
    expect(java.readAsStringSync(), 'java');
  }, testOn: 'linux');

  test('finds the Android tools in the publishers\' lists', () {
    final tools = commandLineToolsRelease(
      '''
<remotePackage path="cmdline-tools;latest"><revision><major>19</major><minor>0</minor></revision>
<archives><archive><complete><checksum type="sha1">aa</checksum><url>w.zip</url></complete><host-os>windows</host-os></archive>
<archive><complete><size>1</size><checksum type="sha1">bb</checksum><url>l.zip</url></complete><host-os>linux</host-os></archive></archives></remotePackage>''',
      Host.linux,
    );
    expect(tools.version, '19.0');
    expect(tools.checksum, 'bb');
    expect('${tools.url}', endsWith('/repository/l.zip'));
  });

  test('refuses names that would break the platform files', () {
    const good = AppExportSettings(name: 'Home', appId: 'com.ali.home');
    expect(good.problem, isNull);
    for (final bad in ['', 'a"b', 'a<b', '@x']) {
      expect(AppExportSettings(name: bad, appId: 'a.b').problem, isNotNull);
    }
    expect(
      const AppExportSettings(name: 'x', appId: 'Home').problem,
      isNotNull,
    );
  });
}
