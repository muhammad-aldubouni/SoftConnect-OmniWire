import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:omni_wire/services/boards/boards_service_imp.dart';
import 'package:omni_wire/domain/entities/board.dart';
import 'package:omni_wire/domain/entities/result.dart';
import 'package:omni_wire/domain/entities/tool.dart';
import 'package:omni_wire/services/toolchain/android_tools.dart';
import 'package:omni_wire/services/toolchain/host.dart';
import 'package:omni_wire/services/toolchain/toolchain.dart';
import 'package:omni_wire/services/toolchain/toolchain_service.dart';

// shortcut: the Windows and macOS downloads have never been run on those.
class ToolchainServiceImp implements ToolchainService {
  ToolchainServiceImp({
    Toolchain? toolchain,
    this.brokerSource = '../borker',
    this.appTemplate = '../app_template',
    this.fetchJson,
  }) : toolchain = toolchain ?? Toolchain.instance;

  /// Reads a publisher's list, in place of the network.
  final Future<Object?> Function(String url)? fetchJson;

  Host get host => toolchain.host;

  final Toolchain toolchain;
  final String brokerSource;
  final String appTemplate;

  @override
  String get folder => toolchain.root;

  @override
  Result<bool> setFolder(String? folder) {
    try {
      toolchain.use(folder);
      return const Result(true, false, '');
    } on StateError catch (error) {
      return Result(false, true, error.message);
    } catch (error) {
      return Result(false, true, 'Could not use the folder: $error');
    }
  }

  String _path(Tool tool) => '${toolchain.root}/${tool.folder}';

  /// Written last, so a half-installed tool does not count.
  File _version(Tool tool) =>
      File('${_path(tool)}/.omniwire-version${host.mark}');

  @override
  Map<Tool, String?> installed() => {
    for (final tool in Tool.values)
      tool: _version(tool).existsSync()
          ? _version(tool).readAsStringSync()
          : null,
  };

  /// Written after the board files and packages are all there.
  File get _complete =>
      File('${toolchain.root}/.omniwire-complete${host.mark}');

  @override
  bool get complete => _complete.existsSync();

  @override
  Future<Result<bool>> installCore(
    Board board, {
    required void Function(String line) onLog,
  }) async {
    try {
      toolchain.require(toolchain.arduinoCli);
      toolchain.updating = true;
      try {
        await _cores([board], onLog);
      } finally {
        toolchain.updating = false;
      }
      return const Result(true, false, '');
    } on StateError catch (error) {
      return Result(false, true, error.message);
    } catch (error) {
      return Result(false, true, 'Could not install the compiler: $error');
    }
  }

  @override
  Future<Result<bool>> update({
    required void Function(String line) onLog,
  }) async {
    try {
      toolchain.updating = true;
      if (!Toolchain.usable(toolchain.root)) {
        throw StateError(
          '${toolchain.root} holds other files. Choose an empty folder.',
        );
      }
      Directory(toolchain.root).createSync(recursive: true);
      toolchain.marker.createSync();
      if (_complete.existsSync()) _complete.deleteSync();
      for (final release in await releases()) {
        if (installed()[release.tool] == release.version) {
          onLog('${release.tool.label} ${release.version} is up to date.');
        } else {
          await install(release, onLog);
        }
      }
      await _extras(onLog);
      _complete.createSync();
      // Installed before means the licence was accepted then. After the mark:
      // a failure here leaves the other tools complete.
      if (androidReady) await _android(onLog);
      onLog('Done.');
      return const Result(true, false, '');
    } catch (error) {
      return Result(false, true, 'Could not update the tools: $error');
    } finally {
      toolchain.updating = false;
    }
  }

  @override
  bool get androidReady => toolchain.android.ready.existsSync();

  @override
  Future<Result<bool>> installAndroid({
    required void Function(String line) onLog,
  }) async {
    try {
      toolchain.require(toolchain.flutter);
      toolchain.updating = true;
      try {
        await _android(onLog);
      } finally {
        toolchain.updating = false;
      }
      return const Result(true, false, '');
    } on StateError catch (error) {
      return Result(false, true, error.message);
    } catch (error) {
      return Result(false, true, 'Could not install the Android tools: $error');
    }
  }

  Future<void> _android(void Function(String line) onLog) async {
    final android = toolchain.android;
    if (android.ready.existsSync()) android.ready.deleteSync();
    await fetchAndroid(
      jdkRelease(await (fetchJson ?? _getJson)(jdkIndex(host))),
      android.jdk,
      'Java',
      onLog,
    );
    await fetchAndroid(
      commandLineToolsRelease(await _getText(googleRepositoryIndex), host),
      '${android.sdk}/cmdline-tools/latest',
      'Android command-line tools',
      onLog,
    );
    final sdk = '--sdk_root=${android.sdk}';
    // The user accepted the licence on screen, which is what these answer.
    await _run(
      android.sdkManager,
      [sdk, '--licenses'],
      onLog,
      extra: toolchain.androidEnvironment,
      input: 'y\n' * 40,
    );
    // Gradle fetches the platform and NDK each build asks for.
    await _run(
      android.sdkManager,
      [sdk, 'platform-tools'],
      onLog,
      extra: toolchain.androidEnvironment,
    );
    await _run(toolchain.flutter, ['precache', '--android'], onLog);
    android.ready.createSync();
  }

  /// Downloads, checks and unpacks [release] into [folder], unless it is there.
  Future<void> fetchAndroid(
    AndroidRelease release,
    String folder,
    String label,
    void Function(String line) onLog,
  ) async {
    final version = File('$folder/.omniwire-version${host.mark}');
    if (version.existsSync() && version.readAsStringSync() == release.version) {
      onLog('$label ${release.version} is up to date.');
      return;
    }
    final work = Directory('${toolchain.root}/.download');
    if (work.existsSync()) work.deleteSync(recursive: true);
    work.createSync(recursive: true);
    try {
      final archive = File('${work.path}/${release.url.pathSegments.last}');
      onLog('Downloading $label ${release.version}…');
      await _download(release.url, archive, onLog);
      final hash = release.sha256 ? sha256 : sha1;
      if ('${await hash.bind(archive.openRead()).first}' != release.checksum) {
        throw StateError('$label: the download is damaged (checksum).');
      }
      onLog('Unpacking $label…');
      final unpacked = Directory('${work.path}/unpacked')..createSync();
      await _unpack(archive, unpacked, onLog);
      // Both come inside a folder of their own.
      final inner = unpacked.listSync().whereType<Directory>().single;
      final target = Directory(folder);
      if (target.existsSync()) target.deleteSync(recursive: true);
      target.parent.createSync(recursive: true);
      inner.renameSync(target.path);
      version.writeAsStringSync(release.version);
    } finally {
      work.deleteSync(recursive: true);
    }
  }

  /// The tar of Windows and macOS opens zips too; Linux's does not.
  Future<void> _unpack(
    File archive,
    Directory into,
    void Function(String line) onLog,
  ) => host == Host.linux && archive.path.endsWith('.zip')
      ? _run('unzip', ['-q', archive.path, '-d', into.path], onLog)
      : _run(
          // Windows' own, not a GNU tar that may come first in PATH.
          host.isWindows
              ? '${Platform.environment['SystemRoot']}\\System32\\tar.exe'
              : 'tar',
          ['-xf', archive.path, '-C', into.path],
          onLog,
        );

  Future<String> _getText(String url) async {
    final client = HttpClient();
    try {
      return await utf8.decodeStream(await _get(client, Uri.parse(url)));
    } finally {
      client.close(force: true);
    }
  }

  /// The newest stable release of each tool, from its own publisher.
  Future<List<ToolRelease>> releases() async {
    final read = fetchJson ?? _getJson;
    final flutter = await read(
      'https://storage.googleapis.com/flutter_infra_release/releases/'
      'releases_${host.flutter}.json',
    ) as Map<String, dynamic>;
    // A Mac has one download for each processor under the same release.
    final stable = (flutter['releases'] as List).firstWhere(
      (r) =>
          r['hash'] == flutter['current_release']['stable'] &&
          (r['dart_sdk_arch'] ?? 'x64') == host.dartArch,
    );

    final go = (await read('https://go.dev/dl/?mode=json') as List).first;
    final goFile = (go['files'] as List).firstWhere(
      (f) =>
          f['os'] == host.goOs &&
          f['arch'] == host.goArch &&
          f['kind'] == 'archive',
    );

    final cli = await read(
      'https://api.github.com/repos/arduino/arduino-cli/releases/latest',
    ) as Map<String, dynamic>;
    final cliFile = (cli['assets'] as List).firstWhere(
      (a) => (a['name'] as String).endsWith('_${host.arduino}'),
    );

    return [
      ToolRelease(
        Tool.flutter,
        stable['version'] as String,
        Uri.parse('${flutter['base_url']}/${stable['archive']}'),
        stable['sha256'] as String,
      ),
      ToolRelease(
        Tool.go,
        (go['version'] as String).replaceFirst('go', ''),
        Uri.parse('https://go.dev/dl/${goFile['filename']}'),
        goFile['sha256'] as String,
      ),
      ToolRelease(
        Tool.arduinoCli,
        (cli['tag_name'] as String).replaceFirst('v', ''),
        Uri.parse(cliFile['browser_download_url'] as String),
        (cliFile['digest'] as String).replaceFirst('sha256:', ''),
      ),
    ];
  }

  /// Downloads, checks and unpacks aside, and swaps last: a failure leaves the
  /// old tool as it was.
  Future<void> install(
    ToolRelease release,
    void Function(String line) onLog,
  ) async {
    final tool = release.tool;
    final work = Directory('${toolchain.root}/.download');
    if (work.existsSync()) work.deleteSync(recursive: true);
    work.createSync(recursive: true);
    final old = Directory('${_path(tool)}.old');
    try {
      final archive = File('${work.path}/${release.url.pathSegments.last}');
      onLog('Downloading ${tool.label} ${release.version}…');
      await _download(release.url, archive, onLog);
      final digest = await sha256.bind(archive.openRead()).first;
      if ('$digest' != release.sha256) {
        throw StateError('${tool.label}: the download is damaged (checksum).');
      }

      onLog('Unpacking ${tool.label}…');
      final unpacked = Directory('${work.path}/unpacked')..createSync();
      await _unpack(archive, unpacked, onLog);
      // Flutter and Go come inside a folder of their own, arduino-cli does not.
      final inner = Directory('${unpacked.path}/${tool.folder}');
      final fresh = inner.existsSync() ? inner : unpacked;

      final target = Directory(_path(tool));
      if (old.existsSync()) old.deleteSync(recursive: true);
      if (target.existsSync()) target.renameSync(old.path);
      fresh.renameSync(target.path);
      try {
        await _run(
          switch (tool) {
            Tool.flutter => toolchain.flutter,
            Tool.go => toolchain.go,
            Tool.arduinoCli => toolchain.arduinoCli,
          },
          [tool == Tool.flutter ? '--version' : 'version'],
          onLog,
        );
      } catch (_) {
        target.deleteSync(recursive: true);
        if (old.existsSync()) old.renameSync(target.path);
        rethrow;
      }
      _version(tool).writeAsStringSync(release.version);
      if (old.existsSync()) old.deleteSync(recursive: true);
    } finally {
      work.deleteSync(recursive: true);
    }
  }

  /// Installs what [boards] are compiled with, asking only their addresses.
  Future<void> _cores(
    List<Board> boards,
    void Function(String line) onLog,
  ) async {
    final only = {
      'ARDUINO_BOARD_MANAGER_ADDITIONAL_URLS': {
        for (final board in boards) ?board.indexUrl,
      }.join(','),
    };
    final cli = toolchain.arduinoCli;
    await _run(cli, ['core', 'update-index'], onLog, extra: only);
    await _run(
      cli,
      [
        'core',
        'install',
        ...{for (final board in boards) board.core},
      ],
      onLog,
      extra: only,
    );
  }

  /// What the tools would otherwise download in the middle of a build.
  Future<void> _extras(void Function(String line) onLog) async {
    final cli = toolchain.arduinoCli;
    final boards = BoardsServiceImp.instance;
    await _cores([
      for (final board in boards.all)
        if (boards.builtIn(board.name)) board,
    ], onLog);
    // One at a time: a wrong address in a board made here must not leave the
    // IDE without its tools.
    for (final board in boards.all) {
      if (boards.builtIn(board.name)) continue;
      try {
        await _cores([board], onLog);
      } catch (error) {
        onLog('The compiler for ${board.label} was not installed: $error');
      }
    }
    await _run(cli, ['lib', 'update-index'], onLog);
    await _run(cli, ['lib', 'upgrade'], onLog);
    await _run(cli, ['lib', 'install', 'PubSubClient'], onLog);
    final downloads = Directory('${toolchain.root}/arduino/downloads');
    if (downloads.existsSync()) downloads.deleteSync(recursive: true);

    await _run(toolchain.flutter, [
      'precache',
      '--web',
      '--${host.flutter}',
    ], onLog);
    await _run(
      toolchain.go,
      ['mod', 'download'],
      onLog,
      folder: Directory(brokerSource).absolute.path,
    );

    // The app template's packages, fetched in a copy to leave it untouched.
    final copy = Directory.systemTemp.createTempSync('omni-pub-');
    try {
      for (final name in ['pubspec.yaml', 'pubspec.lock']) {
        final file = File('$appTemplate/$name');
        if (file.existsSync()) file.copySync('${copy.path}/$name');
      }
      await _run(toolchain.flutter, ['pub', 'get'], onLog, folder: copy.path);
    } finally {
      copy.deleteSync(recursive: true);
    }
  }

  Future<HttpClientResponse> _get(HttpClient client, Uri url) async {
    final request = await client.getUrl(url);
    // GitHub refuses a request without one.
    request.headers.set(HttpHeaders.userAgentHeader, 'toolchain-updater');
    // Unpacked on the way, a file outgrows the length the progress counts to.
    request.headers.set(HttpHeaders.acceptEncodingHeader, 'identity');
    final response = await request.close();
    if (response.statusCode != 200) {
      throw HttpException('Error ${response.statusCode}', uri: url);
    }
    return response;
  }

  Future<Object?> _getJson(String url) async {
    final client = HttpClient();
    try {
      final response = await _get(client, Uri.parse(url));
      return jsonDecode(await utf8.decodeStream(response));
    } finally {
      client.close(force: true);
    }
  }

  Future<void> _download(
    Uri url,
    File into,
    void Function(String line) onLog,
  ) async {
    final client = HttpClient()
      ..connectionTimeout = const Duration(seconds: 30);
    final sink = into.openWrite();
    try {
      final response = await _get(client, url);
      var received = 0, shown = 0;
      await sink.addStream(
        response.map((bytes) {
          received += bytes.length;
          final percent = response.contentLength > 0
              ? received * 100 ~/ response.contentLength
              : 0;
          if (percent >= shown + 10) {
            shown = percent - percent % 10;
            onLog('  $shown%');
          }
          return bytes;
        }),
      );
    } finally {
      await sink.close();
      client.close(force: true);
    }
  }

  Future<void> _run(
    String executable,
    List<String> arguments,
    void Function(String line) onLog, {
    String? folder,
    Map<String, String>? extra,
    String? input,
  }) async {
    final process = await Process.start(
      executable,
      arguments,
      workingDirectory: folder,
      environment: {...toolchain.environment, ...?extra},
      // Windows runs a batch file only through its shell.
      runInShell: executable.endsWith('.bat'),
    );
    if (input != null) {
      process.stdin.write(input);
      // It may stop reading once it has what it needs.
      unawaited(process.stdin.close().catchError((_) {}));
    }
    Future<void> log(Stream<List<int>> stream) => stream
        .transform(const Utf8Decoder(allowMalformed: true))
        .transform(const LineSplitter())
        .forEach(onLog);
    await Future.wait([log(process.stdout), log(process.stderr)]);
    final code = await process.exitCode;
    if (code != 0) {
      throw StateError(
        '${executable.split(RegExp(r'[\\/]')).last} ${arguments.join(' ')} '
        'failed with code $code.',
      );
    }
  }
}
