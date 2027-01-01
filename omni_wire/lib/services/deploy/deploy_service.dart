import 'package:omni_wire/domain/entities/deploy_target.dart';
import 'package:omni_wire/domain/entities/result.dart';

/// Installs and manages a project's broker on a server over SSH.
abstract class DeployService {
  Result<DeployTarget> load(String projectDirectory);

  Result<bool> save(String projectDirectory, DeployTarget target);

  /// Does [action] and returns how the broker is then.
  Future<Result<ServerStatus>> perform(
    String projectDirectory,
    DeployTarget target,
    SshSecrets secrets,
    DeployAction action,
  );
}
