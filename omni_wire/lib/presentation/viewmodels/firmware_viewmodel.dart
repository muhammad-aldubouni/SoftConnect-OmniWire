import 'package:omni_wire/domain/entities/connection_settings.dart';
import 'package:omni_wire/services/provision/provision_service.dart';
import 'package:flutter/foundation.dart';
import 'package:omni_wire/domain/entities/result.dart';
import 'package:omni_wire/services/app_project/app_project_service.dart';
import 'package:omni_wire/services/connection/connection_service.dart';
import 'package:omni_wire/presentation/viewmodels/ide_shell_viewmodel.dart';
import 'package:omni_wire/presentation/viewmodels/notifications_viewmodel.dart';
import 'package:omni_wire/services/code_generator/code_generator_service.dart';
import 'package:omni_wire/services/firmware/firmware_service.dart';
import 'package:omni_wire/services/project/project_servcie.dart';

class FirmwareViewmodel extends ChangeNotifier {
  FirmwareViewmodel(
    this.shell,
    this.generator,
    this.firmware,
    this.projectService,
    this.notices,
    this.connections,
    this.apps, {
    this.provision,
  }) {
    shell.addListener(notifyListeners);
  }

  final IdeShellViewmodel shell;
  final CodeGeneratorService generator;
  final FirmwareService firmware;
  final ProjectServcie projectService;
  final NotificationsViewmodel notices;
  final ConnectionService connections;
  final AppProjectService apps;
  final ProvisionService? provision;

  List<String> ports = [];
  String? port;
  final List<String> log = [];
  bool busy = false;

  /// What the running build is doing.
  String stage = '';

  /// Upload progress from 0 to 1, or null when it cannot be measured.
  double? progress;

  /// Share of the board's memory the last build used, from 0 to 1.
  double? flashUsed;
  double? ramUsed;
  bool _uploading = false;

  /// The sketch for the open project, or why it cannot be generated.
  ({String code, String error}) preview() {
    final project = shell.currentProject;
    if (project == null) {
      return (code: '', error: 'Create or open a project first.');
    }
    final result = generator.generate(project);
    return (code: result.data ?? '', error: result.errorMessage);
  }

  Future<void> refreshPorts() async {
    final result = await firmware.ports();
    ports = result.data ?? [];
    if (!ports.contains(port)) port = ports.firstOrNull;
    if (result.error) notices.error(result.errorMessage);
    notifyListeners();
  }

  void selectPort(String? value) {
    port = value;
    notifyListeners();
  }

  Future<void> build({required bool upload}) async {
    final project = shell.currentProject;
    final directory = projectService.projectDirectory;
    if (busy || project == null || directory == null) return;
    if (upload && port == null) {
      notices.error('Plug in the board, then refresh the ports.');
      return;
    }

    String? header;
    if (generator.usesApp(project)) {
      final made = await _connectionHeader(directory);
      if (made.error) {
        notices.error(made.errorMessage);
        return;
      }
      header = made.data;
    }

    busy = true;
    log.clear();
    stage = 'Preparing';
    progress = flashUsed = ramUsed = null;
    _uploading = upload;
    notifyListeners();

    final result = await firmware.build(
      project,
      directory,
      port: upload ? port : null,
      connectionHeader: header,
      onLog: (line) {
        log.add(line);
        _track(line);
        notifyListeners();
      },
    );

    busy = false;
    if (result.error) {
      notices.error(result.errorMessage);
    } else {
      notices.success(upload ? 'Uploaded.' : 'Compiled.');
    }
    notifyListeners();
  }

  Future<Result<String>> _connectionHeader(String directory) async {
    var settings = connections.load(directory);
    if (settings.error) return Result(null, true, settings.errorMessage);
    final typed = settings.data!;
    if (!typed.custom && provision != null) {
      // Everything but the Wi-Fi is made by OmniWire.
      final made = await provision!.ensureReady(directory);
      final board = made.data;
      if (board == null) return Result(null, true, made.errorMessage);
      if (made.error) notices.error('Broker: ${made.errorMessage}');
      settings = Result(
        ConnectionSettings(
          wifiName: typed.wifiName,
          wifiPassword: typed.wifiPassword,
          host: board.host,
          port: board.port,
          secure: board.secure,
          caCertificate: board.caCertificate,
          username: board.username,
          password: board.password,
          custom: true,
        ),
        false,
        '',
      );
    }
    final device = apps.deviceName(directory);
    if (device.error) return device;
    final header = generator.connectionHeader(settings.data!, device.data!);
    return header.error
        ? Result(null, true, 'Connection settings: ${header.errorMessage}')
        : header;
  }

  /// Reads the stage and the numbers out of arduino-cli's output.
  void _track(String line) {
    double? percent(String pattern) {
      final match = RegExp(pattern).firstMatch(line);
      return match == null ? null : double.parse(match[1]!) / 100;
    }

    if (line.startsWith(r'$ arduino-cli lib install')) {
      stage = 'Installing libraries';
    } else if (line.startsWith(r'$ arduino-cli compile')) {
      stage = 'Compiling';
    } else if (line.contains('Sketch uses')) {
      flashUsed = percent(r'\((\d+)%\)');
      if (_uploading) stage = 'Uploading';
    } else if (line.contains('Global variables use')) {
      ramUsed = percent(r'\((\d+)%\)');
    } else if (line.contains('Writing at')) {
      stage = 'Uploading';
      progress = percent(r'(\d+(?:\.\d+)?)\s*%')?.clamp(0, 1);
    }
  }

  @override
  void dispose() {
    shell.removeListener(notifyListeners);
    super.dispose();
  }
}
