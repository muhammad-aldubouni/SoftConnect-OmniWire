import 'package:flutter_test/flutter_test.dart';
import 'package:omni_wire/domain/entities/deploy_target.dart';
import 'package:omni_wire/domain/entities/project.dart';
import 'package:omni_wire/domain/entities/board.dart';
import 'package:omni_wire/domain/entities/result.dart';
import 'package:omni_wire/presentation/viewmodels/export_viewmodel.dart';
import 'package:omni_wire/presentation/viewmodels/ide_shell_viewmodel.dart';
import 'package:omni_wire/presentation/viewmodels/live_deploy_viewmodel.dart';
import 'package:omni_wire/presentation/viewmodels/notifications_viewmodel.dart';
import 'package:omni_wire/presentation/views/deploy.dart';
import 'package:omni_wire/services/deploy/deploy_service.dart';
import 'package:omni_wire/services/export/export_service_imp.dart';
import 'package:omni_wire/services/project/project_servcie.dart';
import 'package:state_shell/material.dart';

class _Projects implements ProjectServcie {
  @override
  String? projectDirectory = '/shop';

  @override
  Result<bool> saveProject(Project? project) => throw UnimplementedError();

  @override
  Future<Result<Project>> loadProject() => throw UnimplementedError();

  @override
  Future<Result<Project>> createProject(String name, Board board) =>
      throw UnimplementedError();
}

class _Deployer implements DeployService {
  DeployTarget saved = const DeployTarget();
  final done = <DeployAction>[];

  @override
  Result<DeployTarget> load(String projectDirectory) =>
      Result(saved, false, '');

  @override
  Result<bool> save(String projectDirectory, DeployTarget target) {
    saved = target;
    return const Result(true, false, '');
  }

  @override
  Future<Result<ServerStatus>> perform(
    String projectDirectory,
    DeployTarget target,
    SshSecrets secrets,
    DeployAction action,
  ) async {
    if (target.fingerprint.isEmpty) {
      return const Result(
        ServerStatus(unknownFingerprint: 'ssh-ed25519 SHA256:abc'),
        false,
        '',
      );
    }
    done.add(action);
    return Result(
      ServerStatus(
        state: action == DeployAction.stop
            ? BrokerState.stopped
            : BrokerState.running,
        system: 'Linux, amd64',
        log: 'listening',
      ),
      false,
      '',
    );
  }
}

void main() {
  testWidgets('trust a server, see it running, stop it', (tester) async {
    tester.view.physicalSize = const Size(900, 1900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final projects = _Projects();
    final deployer = _Deployer();
    final shell = IdeShellViewmodel(projects);
    final notices = NotificationsViewmodel();
    final server = LiveDeployViewmodel(deployer, projects, shell, notices);
    final zip = ExportViewmodel(ExportServiceImp(), projects, shell, notices);

    // Rebuilt by the viewmodel, as under Deploy.
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: ListenableBuilder(
            listenable: server,
            builder: (context, _) =>
                DeployForm(vm: zip, server: server, live: true),
          ),
        ),
      ),
    );

    Future<void> tap(String text) async {
      await tester.ensureVisible(find.text(text));
      await tester.tap(find.text(text));
      await tester.pumpAndSettle();
    }

    await tester.enterText(
      find.widgetWithText(TextField, 'SSH address'),
      '203.0.113.10',
    );
    await tester.enterText(find.widgetWithText(TextField, 'User name'), 'root');
    await tester.enterText(
      find.widgetWithText(TextField, 'Password (login and sudo)'),
      'pw',
    );
    await tap('Check status');
    expect(find.text('ssh-ed25519 SHA256:abc'), findsOneWidget);

    await tap('Trust and continue');
    expect(find.text('Running · Linux, amd64'), findsOneWidget);
    expect(deployer.saved.fingerprint, 'ssh-ed25519 SHA256:abc');
    await tap('Stop');
    expect(find.text('Stopped · Linux, amd64'), findsOneWidget);

    // Another project gets none of this one's passwords.
    projects.projectDirectory = '/other';
    expect(server.secrets.password, '');
    expect(server.status, isNull);

    // Another address gets none of this one's accepted identity.
    await tester.enterText(
      find.widgetWithText(TextField, 'SSH address'),
      '203.0.113.11',
    );
    await tap('Check status');
    expect(deployer.saved.fingerprint, '');
    expect(deployer.done, [DeployAction.check, DeployAction.stop]);
    await tester.pump(const Duration(seconds: 5));
  });
}
