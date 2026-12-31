import 'package:omni_wire/domain/entities/broker_settings.dart';
import 'package:omni_wire/domain/entities/result.dart';

/// A project's own broker, kept in its `broker/` folder.
abstract interface class BrokerService {
  Result<BrokerSettings> load(String projectDirectory);
  Result<bool> save(String projectDirectory, BrokerSettings settings);

  Result<List<BrokerLogin>> logins(String projectDirectory);

  /// Returns the new login's password, which is not kept anywhere.
  Future<Result<String>> addLogin(
    String projectDirectory,
    String name,
    String topics,
  );
  Result<bool> removeLogin(String projectDirectory, String name);

  /// The text of `ca.crt`, or null before it is made.
  String? authority(String projectDirectory);

  /// Makes the server certificate for [host]. The authority that signs it is
  /// kept unless [newAuthority], so boards need not be uploaded again.
  Future<Result<bool>> makeCertificates(
    String projectDirectory,
    String host, {
    bool newAuthority = false,
    int days = BrokerSettings.maxCertificateDays,
  });

  /// The project whose broker is running, or null.
  String? get running;

  /// Builds and starts the broker. [onExit] reports it stopping by itself.
  Future<Result<bool>> start(
    String projectDirectory, {
    required void Function(String output) onExit,
  });
  Future<void> stop();
}
