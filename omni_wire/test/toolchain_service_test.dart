import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:omni_wire/domain/entities/result.dart';
import 'package:omni_wire/domain/entities/tool.dart';
import 'package:omni_wire/presentation/viewmodels/toolchain_viewmodel.dart';
import 'package:omni_wire/services/app_previewer/app_preview_runner_service.dart';
import 'package:omni_wire/services/toolchain/android_tools.dart';
import 'package:omni_wire/services/toolchain/host.dart';
import 'package:omni_wire/services/toolchain/toolchain.dart';
import 'package:omni_wire/services/toolchain/toolchain_service_imp.dart';

class _Lines extends ToolchainServiceImp {
  @override
  Future<Result<bool>> update({
    required void Function(String line) onLog,
  }) async {
    for (final line in [
      'Downloading Go…',
      '  10%',
      '  20%',
      'Unpacking Go…',
      '[=  ] 25% x',
      '[== ] 50% x',
    ]) {
      onLog(line);
    }
    return const Result(true, false, '');
  }
}

void main() {
  test('a bad download or a broken tool keeps the old one', () async {
    final work = Directory.systemTemp.createTempSync('omni-tools-');
    addTearDown(() => work.deleteSync(recursive: true));
    final served = <String, List<int>>{};
    final server = await HttpServer.bind('127.0.0.1', 0);
    addTearDown(server.close);
    server.listen((request) {
      request.response.add(served[request.uri.pathSegments.last]!);
      request.response.close();
    });
    final tools = ToolchainServiceImp(
      toolchain: Toolchain('${work.path}/tools'),
    );

    ToolRelease release(String version, {int exit = 0, String? sha}) {
      final source = Directory('${work.path}/$version/go/bin')
        ..createSync(recursive: true);
      File('${source.path}/go').writeAsStringSync('#!/bin/sh\nexit $exit\n');
      Process.runSync('chmod', ['+x', '${source.path}/go']);
      final name = '$version.tar.gz';
      Process.runSync('tar', [
        '-czf',
        '${work.path}/$name',
        '-C',
        '${work.path}/$version',
        'go',
      ]);
      served[name] = File('${work.path}/$name').readAsBytesSync();
      return ToolRelease(
        Tool.go,
        version,
        Uri.parse('http://127.0.0.1:${server.port}/$name'),
        sha ?? '${sha256.convert(served[name]!)}',
      );
    }

    await tools.install(release('1'), (_) {});
    expect(tools.installed()[Tool.go], '1');
    await expectLater(
      tools.install(release('2', sha: 'wrong'), (_) {}),
      throwsStateError,
    );
    await expectLater(
      tools.install(release('3', exit: 1), (_) {}),
      throwsStateError,
    );
    expect(tools.installed()[Tool.go], '1');
    await tools.install(release('4'), (_) {});
    expect(tools.installed()[Tool.go], '4');
  });

  test('only an empty or OmniWire folder can hold the tools', () {
    final work = Directory.systemTemp.createTempSync('omni-folder-');
    addTearDown(() => work.deleteSync(recursive: true));
    final saved = File('${work.path}/config/folder');
    final tools = ToolchainServiceImp(
      toolchain: Toolchain('${work.path}/first', saved),
    );
    File('${work.path}/mine/go/keep').createSync(recursive: true);
    expect(tools.setFolder('${work.path}/mine').error, true);
    expect(tools.folder, '${work.path}/first');
    expect(tools.setFolder('${work.path}/second').error, false);
    expect(Toolchain(null, saved).root, '${work.path}/second');
    expect(tools.setFolder(null).error, false);
    expect(tools.folder, Toolchain.defaultFolder);
    expect(saved.existsSync(), false);
  });

  test('each computer gets its own downloads', () async {
    // The publishers' own names, as on their release pages.
    const flutter = {
      'current_release': {'stable': 'h'},
      'base_url': 'https://f',
      'releases': [
        {
          'hash': 'h',
          'dart_sdk_arch': 'x64',
          'version': '3',
          'sha256': 's',
          'archive': 'x64.zip',
        },
        {
          'hash': 'h',
          'dart_sdk_arch': 'arm64',
          'version': '3',
          'sha256': 's',
          'archive': 'arm64.zip',
        },
      ],
    };
    final go = [
      {
        'version': 'go1',
        'files': [
          for (final os in ['linux', 'windows', 'darwin'])
            for (final arch in ['amd64', 'arm64'])
              {
                'os': os,
                'arch': arch,
                'kind': 'archive',
                'sha256': 's',
                'filename': 'go1.$os-$arch',
              },
        ],
      },
    ];
    final cli = {
      'tag_name': 'v1',
      'assets': [
        for (final name in [
          'Linux_64bit.tar.gz',
          'Windows_64bit.msi',
          'Windows_64bit.zip',
          'macOS_64bit.tar.gz',
          'macOS_ARM64.tar.gz',
        ])
          {
            'name': 'arduino-cli_1_$name',
            'digest': 'sha256:s',
            'browser_download_url': 'https://a/arduino-cli_1_$name',
          },
      ],
    };

    const wanted = {
      Host.linux: ['x64.zip', 'go1.linux-amd64', 'Linux_64bit.tar.gz'],
      Host.windows: ['x64.zip', 'go1.windows-amd64', 'Windows_64bit.zip'],
      Host.mac: ['x64.zip', 'go1.darwin-amd64', 'macOS_64bit.tar.gz'],
      Host.macArm: ['arm64.zip', 'go1.darwin-arm64', 'macOS_ARM64.tar.gz'],
    };
    for (final MapEntry(key: host, value: names) in wanted.entries) {
      final asked = <String>[];
      final releases = await ToolchainServiceImp(
        toolchain: Toolchain('/t', null, host),
        fetchJson: (url) async {
          asked.add(url);
          return url.contains('flutter')
              ? flutter
              : url.contains('go.dev')
              ? go
              : cli;
        },
      ).releases();
      expect(asked.first, endsWith('releases_${host.flutter}.json'));
      for (var i = 0; i < 3; i++) {
        expect('${releases[i].url}', endsWith(names[i]));
      }
    }
  });

  test('programs are named as each computer runs them', () {
    final windows = Toolchain('/t', null, Host.windows);
    expect(windows.flutter, endsWith(r'\flutter\bin\flutter.bat'));
    expect(windows.go, endsWith(r'\go\bin\go.exe'));
    expect(windows.android.sdkManager, endsWith(r'\bin\sdkmanager.bat'));
    expect(windows.android.sdkManager, isNot(contains('/')));
    final mac = Toolchain('/t', null, Host.macArm);
    expect(mac.flutter, '/t/flutter/bin/flutter');
    expect(mac.android.keytool, '/t/android/jdk/Contents/Home/bin/keytool');
    expect(jdkIndex(Host.macArm), contains('architecture=aarch64&os=mac&'));

    const archive = '<checksum type="sha1">a</checksum>';
    final list =
        '<remotePackage path="cmdline-tools;latest">'
        '<revision><major>1</major><minor>0</minor></revision>'
        '<archive>$archive<url>x.zip</url><host-os>macosx</host-os>'
        '<host-arch>x64</host-arch></archive>'
        '<archive>$archive<url>arm.zip</url><host-os>macosx</host-os>'
        '<host-arch>aarch64</host-arch></archive></remotePackage>';
    expect(
      '${commandLineToolsRelease(list, Host.mac).url}',
      endsWith('/x.zip'),
    );
    expect(
      '${commandLineToolsRelease(list, Host.macArm).url}',
      endsWith('/arm.zip'),
    );
  });

  test('a newer percentage takes the place of the last', () async {
    final vm = ToolchainViewmodel(_Lines(), inUse: () => false);
    await vm.update();
    expect(vm.log, [
      'Downloading Go…',
      '  20%',
      'Unpacking Go…',
      '[== ] 50% x',
    ]);
  });

  test('the default folder survives a build', () {
    expect(
      Toolchain.defaultFor(
        r'C:\code\repo\omni_wire\build\windows\x64\runner\Debug\omni_wire.exe',
      ),
      r'C:\code\repo/toolchain',
    );
    expect(
      Toolchain.defaultFor('/Apps/OmniWire.app/Contents/MacOS/omni_wire'),
      '/Apps/toolchain',
    );
    expect(Toolchain.defaultFor('/opt/ow/omni_wire'), '/opt/ow/toolchain');
    expect(
      Toolchain.defaultFor(
        '/code/repo/omni_wire/build/linux/x64/debug/bundle/omni_wire',
      ),
      '/code/repo/toolchain',
    );
  });

  test('packages listed from another Flutter are forgotten', () {
    final app = Directory.systemTemp.createTempSync('omni-app-');
    addTearDown(() => app.deleteSync(recursive: true));
    final file = File('${app.path}/.dart_tool/package_config.json')
      ..createSync(recursive: true)
      ..writeAsStringSync('{"pubCache": "file:///tools/pub-cache"}');
    AppPreviewRunnerService.forgetOtherSdk(app.path, '/tools');
    expect(file.existsSync(), true);
    file.writeAsStringSync('{"pubCache": "file:///home/a/.pub-cache"}');
    AppPreviewRunnerService.forgetOtherSdk(app.path, '/tools');
    expect(file.existsSync(), false);
  });
}
