import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:dartssh2/dartssh2.dart';
import 'package:omni_wire/domain/entities/deploy_target.dart';
import 'package:omni_wire/services/deploy/remote_shell.dart';

class SshShell implements RemoteShell {
  SshShell._(this.client);

  final SSHClient client;

  static const _wait = Duration(seconds: 20);

  static Future<RemoteShell> connect(
    DeployTarget target,
    SshSecrets secrets,
  ) async {
    final keys = target.keyPath.isEmpty
        ? null
        : SSHKeyPair.fromPem(
            File(target.keyPath).readAsStringSync(),
            secrets.passphrase.isEmpty ? null : secrets.passphrase,
          );
    var seen = '';
    final client = SSHClient(
      await SSHSocket.connect(
        target.host,
        int.parse(target.port),
        timeout: _wait,
      ),
      username: target.user,
      identities: keys,
      onPasswordRequest: keys == null ? () => secrets.password : null,
      onUserInfoRequest: keys == null
          ? (request) => [for (final _ in request.prompts) secrets.password]
          : null,
      // Refused here, before anything secret is sent.
      onVerifyHostKey: (type, fingerprint) {
        // The library gives it as text, as ssh-keygen prints it.
        seen = '$type ${utf8.decode(fingerprint)}';
        return seen == target.fingerprint;
      },
    );
    try {
      await client.authenticated.timeout(_wait);
    } catch (_) {
      client.close();
      if (seen.isNotEmpty && seen != target.fingerprint) {
        throw UnknownServer(seen);
      }
      rethrow;
    }
    return SshShell._(client);
  }

  @override
  Future<RemoteOutput> run(String command, {String? input}) async {
    final session = await client.execute(command);
    if (input != null) {
      session.stdin.add(Uint8List.fromList(utf8.encode(input)));
    }
    await session.stdin.close();
    final out = BytesBuilder();
    final errors = BytesBuilder();
    await Future.wait([
      session.stdout.forEach(out.add),
      session.stderr.forEach(errors.add),
    ]).timeout(const Duration(minutes: 3));
    await session.done;
    String text(BytesBuilder bytes) =>
        utf8.decode(bytes.takeBytes(), allowMalformed: true);
    return (
      code: session.exitCode ?? -1,
      output: text(out),
      errors: text(errors),
    );
  }

  @override
  Future<void> upload(String directory, Map<String, List<int>> files) async {
    final sftp = await client.sftp();
    final private = SftpFileAttrs(
      mode: SftpFileMode(
        groupRead: false,
        groupWrite: false,
        groupExecute: false,
        otherRead: false,
        otherWrite: false,
        otherExecute: false,
      ),
    );
    final made = <String>{};
    Future<void> folder(String path) async {
      if (made.add(path)) await sftp.mkdir(path, private);
    }

    await folder(directory);
    // Again: a server may ignore the mode while making the folder.
    await sftp.setStat(directory, private);
    for (final MapEntry(:key, :value) in files.entries) {
      final parts = key.split('/');
      if (parts.length > 1) await folder('$directory/${parts.first}');
      final file = await sftp.open(
        '$directory/$key',
        mode:
            SftpFileOpenMode.create |
            SftpFileOpenMode.write |
            SftpFileOpenMode.truncate,
      );
      await file.writeBytes(Uint8List.fromList(value));
      await file.close();
    }
    sftp.close();
  }

  @override
  void close() => client.close();
}
