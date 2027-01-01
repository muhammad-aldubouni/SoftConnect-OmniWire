import 'package:omni_wire/domain/entities/export_settings.dart';

/// A server reached over SSH, and how its broker is set up. No password is
/// part of it, because this is what gets saved.
class DeployTarget {
  const DeployTarget({
    this.host = '',
    this.port = '22',
    this.user = '',
    this.keyPath = '',
    this.fingerprint = '',
    this.server = const ExportSettings(),
  });

  final String host;
  final String port;
  final String user;

  /// A private key on this computer; empty to log in with the password.
  final String keyPath;

  /// The server's identity as first accepted.
  final String fingerprint;
  final ExportSettings server;

  DeployTarget trusting(String fingerprint) => DeployTarget(
    host: host,
    port: port,
    user: user,
    keyPath: keyPath,
    fingerprint: fingerprint,
    server: server,
  );

  /// What stops a connection, or null.
  String? get problem {
    if (!RegExp(r'^[A-Za-z0-9][A-Za-z0-9.:-]*$').hasMatch(host)) {
      return "Enter the server's name or IP.";
    }
    final number = int.tryParse(port);
    if (number == null || number < 1 || number > 65535) {
      return 'The SSH port must be a number from 1 to 65535.';
    }
    if (user.isEmpty) return 'Enter the user name.';
    return null;
  }
}

/// Kept in memory only.
class SshSecrets {
  const SshSecrets({this.password = '', this.passphrase = ''});

  /// To log in, and for sudo.
  final String password;

  /// Of the private key.
  final String passphrase;
}

enum DeployAction { check, deploy, start, stop, restart, uninstall }

enum BrokerState { missing, running, stopped }

class ServerStatus {
  const ServerStatus({
    this.state = BrokerState.missing,
    this.system = '',
    this.log = '',
    this.unknownFingerprint = '',
  });

  final BrokerState state;

  /// Such as "Linux, arm64".
  final String system;
  final String log;

  /// Set when the server's identity still has to be accepted.
  final String unknownFingerprint;
}
