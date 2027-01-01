import 'package:omni_wire/domain/entities/deploy_target.dart';

typedef RemoteOutput = ({int code, String output});

/// A connection to a server.
abstract class RemoteShell {
  Future<RemoteOutput> run(String command, {String? input});

  /// Makes [directory] in the login folder, private to that user, and writes
  /// [files] into it.
  Future<void> upload(String directory, Map<String, List<int>> files);

  void close();
}

typedef RemoteConnect = Future<RemoteShell> Function(
  DeployTarget target,
  SshSecrets secrets,
);

/// The server showed an identity other than the accepted one.
class UnknownServer implements Exception {
  const UnknownServer(this.fingerprint);

  final String fingerprint;
}
