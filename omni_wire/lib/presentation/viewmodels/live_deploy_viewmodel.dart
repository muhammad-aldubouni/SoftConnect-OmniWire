import 'package:flutter/foundation.dart';
import 'package:omni_wire/domain/entities/deploy_target.dart';
import 'package:omni_wire/presentation/viewmodels/ide_shell_viewmodel.dart';
import 'package:omni_wire/presentation/viewmodels/notifications_viewmodel.dart';
import 'package:omni_wire/services/deploy/deploy_service.dart';
import 'package:omni_wire/services/project/project_servcie.dart';

class LiveDeployViewmodel extends ChangeNotifier {
  LiveDeployViewmodel(this.deployer, this.projects, this.shell, this.notices) {
    shell.addListener(notifyListeners);
  }

  final DeployService deployer;
  final ProjectServcie projects;
  final IdeShellViewmodel shell;
  final NotificationsViewmodel notices;

  /// What is running, or null.
  DeployAction? busy;

  SshSecrets _secrets = const SshSecrets();
  String? _secretsProject;

  /// Typed once per run of the IDE, never written to disk. Each project's
  /// passwords stay with it, so they never reach another's server.
  SshSecrets get secrets =>
      _secretsProject == directory ? _secrets : const SshSecrets();

  set secrets(SshSecrets typed) {
    _secrets = typed;
    _secretsProject = directory;
  }

  ServerStatus? _status;
  ({DeployTarget target, DeployAction action, String fingerprint})? _trust;
  String? _project;

  String? get directory => projects.projectDirectory;

  /// The last status of the open project's server.
  ServerStatus? get status => _project == directory ? _status : null;

  /// A server identity waiting to be accepted.
  String? get unknownServer =>
      _project == directory ? _trust?.fingerprint : null;

  DeployTarget load() {
    final loaded = deployer.load(directory!);
    if (loaded.error) notices.error(loaded.errorMessage);
    return loaded.data ?? const DeployTarget();
  }

  bool save(DeployTarget target) {
    final saved = deployer.save(directory!, target);
    if (saved.error) notices.error(saved.errorMessage);
    return !saved.error;
  }

  Future<void> perform(DeployTarget target, DeployAction action) async {
    final project = directory!;
    if (busy != null) return;
    if (target.problem case final problem?) {
      notices.error(problem);
      return;
    }
    if (!save(target)) return;
    busy = action;
    _trust = null;
    if (_project != project) _status = null;
    _project = project;
    notifyListeners();
    try {
      final done = await deployer.perform(project, target, secrets, action);
      if (done.error) {
        _status = null;
        notices.error(done.errorMessage);
      } else if (done.data!.unknownFingerprint.isNotEmpty) {
        _trust = (
          target: target,
          action: action,
          fingerprint: done.data!.unknownFingerprint,
        );
      } else {
        _status = done.data;
        if (action == DeployAction.deploy) notices.success('Deployed.');
      }
    } finally {
      busy = null;
      notifyListeners();
    }
  }

  /// Accepts the identity shown, and does what was asked.
  Future<DeployTarget?> trust() async {
    final waiting = _trust;
    if (waiting == null || _project != directory) return null;
    final target = waiting.target.trusting(waiting.fingerprint);
    await perform(target, waiting.action);
    return target;
  }

  void refuse() {
    _trust = null;
    notifyListeners();
  }

  @override
  void dispose() {
    shell.removeListener(notifyListeners);
    super.dispose();
  }
}
