import 'dart:convert';
import 'dart:io';

import 'package:omni_wire/domain/entities/broker_settings.dart';
import 'package:omni_wire/domain/entities/connection_settings.dart';
import 'package:omni_wire/domain/entities/result.dart';
import 'package:omni_wire/services/app_project/app_project_service.dart';
import 'package:omni_wire/services/broker/broker_service.dart';
import 'package:omni_wire/services/provision/provision_service.dart';

class ProvisionServiceImp implements ProvisionService {
  ProvisionServiceImp(this.brokers, this.apps, {required this.addresses});

  static const boardLogin = 'omniwire_board';
  static const appLogin = 'omniwire_app';

  final BrokerService brokers;
  final AppProjectService apps;

  /// This computer's addresses on its networks.
  final Future<List<String>> Function() addresses;

  final Set<String> _paused = {};
  Future<void> _last = Future.value();
  void Function(String output) _onExit = (_) {};

  @override
  set onExit(void Function(String output) listener) => _onExit = listener;

  @override
  void pause(String projectDirectory) => _paused.add(projectDirectory);

  @override
  void resume(String projectDirectory) => _paused.remove(projectDirectory);

  // One at a time, or two callers would make the same login twice.
  @override
  Future<Result<ConnectionSettings>> ensureReady(String projectDirectory) {
    final next = _last.then((_) => _ensure(projectDirectory));
    _last = next;
    return next;
  }

  Future<Result<ConnectionSettings>> _ensure(String project) async {
    try {
      final device = apps.deviceName(project);
      if (device.error) return Result(null, true, device.errorMessage);
      final settings = await _settings(project);

      final passwords = File('$project/logins.json');
      final known = passwords.existsSync()
          ? (jsonDecode(passwords.readAsStringSync()) as Map<String, dynamic>)
                .cast<String, String>()
          : <String, String>{};
      final existing = brokers.logins(project);
      if (existing.error) return Result(null, true, existing.errorMessage);
      final names = {for (final login in existing.data!) login.name};
      var added = false;
      for (final name in [boardLogin, appLogin]) {
        if (names.contains(name) && known[name] != null) continue;
        // Its password was lost, so nothing can be using it.
        if (names.contains(name)) brokers.removeLogin(project, name);
        final made = await brokers.addLogin(
          project,
          name,
          'devices/${device.data}/#',
        );
        if (made.error) return Result(null, true, made.errorMessage);
        known[name] = made.data!;
        added = true;
        _savePrivately(passwords, jsonEncode(known));
      }

      final app = apps.findApp(project)!;
      final written = apps.writeLogin(
        app,
        settings.wsPort.isNotEmpty
            ? 'ws://${settings.host}:${settings.wsPort}'
            : settings.wssPort.isNotEmpty
            ? 'wss://${settings.host}:${settings.wssPort}'
            : null,
        appLogin,
        known[appLogin]!,
      );
      if (written.error) return Result(null, true, written.errorMessage);

      final secure = settings.tcpPort.isEmpty;
      final board = ConnectionSettings(
        host: settings.host,
        port: secure ? settings.mqttsPort : settings.tcpPort,
        secure: secure,
        caCertificate: secure ? brokers.authority(project) ?? '' : '',
        username: boardLogin,
        password: known[boardLogin]!,
        custom: true, // complete, so it is checked like a typed one
      );
      if (!_paused.contains(project) && (added || brokers.running != project)) {
        final started = await brokers.start(project, onExit: _onExit);
        if (started.error) return Result(board, true, started.errorMessage);
      }
      return Result(board, false, '');
    } catch (error) {
      return Result(null, true, 'Could not set up the broker: $error');
    }
  }

  /// The project's broker settings, filled in where nothing was chosen.
  Future<BrokerSettings> _settings(String project) async {
    final fresh = !File('$project/broker/broker.json').existsSync();
    final loaded = brokers.load(project);
    if (loaded.error) throw StateError(loaded.errorMessage);
    final old = loaded.data!;
    final local = await addresses();
    // An IP that is no longer ours changed with the network; a name stays.
    final stale =
        old.host.isEmpty ||
        (InternetAddress.tryParse(old.host) != null &&
            !local.contains(old.host));
    if (stale && local.isEmpty) {
      throw StateError('This computer is not connected to a network.');
    }
    if (!fresh && !stale) return old;
    final next = BrokerSettings(
      host: stale ? local.first : old.host,
      listen: old.listen,
      // Chosen once: the board has the port built in.
      tcpPort: fresh ? await _free(1883) : old.tcpPort,
      mqttsPort: old.mqttsPort,
      wsPort: fresh ? await _free(8083) : old.wsPort,
      wssPort: old.wssPort,
      certificateDays: old.certificateDays,
    );
    final saved = brokers.save(project, next);
    if (saved.error) throw StateError(saved.errorMessage);
    return next;
  }

  Future<String> _free(int from) async {
    for (var port = from; port < from + 20; port++) {
      try {
        await (await ServerSocket.bind(InternetAddress.anyIPv6, port)).close();
        return '$port';
      } on SocketException {
        continue;
      }
    }
    return '$from';
  }

  void _savePrivately(File file, String text) {
    if (!file.existsSync()) file.createSync();
    if (!Platform.isWindows) Process.runSync('chmod', ['600', file.path]);
    file.writeAsStringSync(text);
  }
}
