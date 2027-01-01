import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:omni_wire/domain/entities/tool.dart';
import 'package:omni_wire/services/app_previewer/app_preview_runner_service.dart';
import 'package:omni_wire/services/toolchain/toolchain.dart';
import 'package:omni_wire/services/toolchain/toolchain_service_imp.dart';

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

  test('the default folder survives a build', () {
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
