import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:omni_wire/domain/entities/broker_settings.dart';
import 'package:omni_wire/domain/entities/connection_settings.dart';
import 'package:omni_wire/presentation/viewmodels/ide_shell_viewmodel.dart';
import 'package:omni_wire/presentation/viewmodels/notifications_viewmodel.dart';
import 'package:omni_wire/services/app_project/app_project_service.dart';
import 'package:omni_wire/services/broker/broker_service.dart';
import 'package:omni_wire/services/connection/connection_service.dart';
import 'package:omni_wire/services/project/project_servcie.dart';

/// The broker of the open project.
class BrokerViewmodel extends ChangeNotifier {
  BrokerViewmodel(
    this.shell,
    this.projects,
    this.brokers,
    this.connections,
    this.apps,
    this.notices,
  ) {
    shell.addListener(_projectChanged);
  }

  final IdeShellViewmodel shell;
  final ProjectServcie projects;
  final BrokerService brokers;
  final ConnectionService connections;
  final AppProjectService apps;
  final NotificationsViewmodel notices;

  String? get directory => projects.projectDirectory;
  bool get running => directory != null && brokers.running == directory;

  bool busy = false;

  /// Logins or certificates changed since the broker read them.
  bool stale = false;

  /// What the broker printed when it failed.
  String output = '';

  /// The login just added; its password cannot be read again.
  ({String name, String password})? added;
  String? _addedIn;

  void _projectChanged() {
    // One project's broker would hold the next one's ports.
    if (brokers.running != null && brokers.running != directory) {
      unawaited(brokers.stop());
      stale = false;
    }
    if (_addedIn != directory) {
      added = null;
      output = '';
    }
    notifyListeners();
  }

  BrokerSettings load() {
    final result = brokers.load(directory!);
    if (result.error) notices.error(result.errorMessage);
    return result.data ?? const BrokerSettings();
  }

  bool save(BrokerSettings settings) {
    if (settings.problem case final problem?) {
      notices.error(problem);
      return false;
    }
    final result = brokers.save(directory!, settings);
    if (result.error) {
      notices.error(result.errorMessage);
      return false;
    }
    stale = running;
    notifyListeners();
    return true;
  }

  Future<void> _work(Future<void> Function() job) async {
    if (busy) return;
    busy = true;
    notifyListeners();
    try {
      await job();
    } finally {
      busy = false;
      notifyListeners();
    }
  }

  Future<void> start(BrokerSettings settings) => _work(() async {
    if (!save(settings)) return;
    output = '';
    final result = await brokers.start(
      directory!,
      onExit: (text) {
        output = text;
        notices.error('The broker stopped.');
        notifyListeners();
      },
    );
    if (result.error) {
      output = result.errorMessage;
      notices.error('The broker did not start.');
    } else {
      stale = false;
      notices.success('Broker running.');
    }
  });

  Future<void> stop() => _work(() async {
    await brokers.stop();
    stale = false;
  });

  List<BrokerLogin> get logins {
    final result = brokers.logins(directory!);
    return result.data ?? const [];
  }

  String? get authority => brokers.authority(directory!);

  Future<void> addLogin(String name) => _work(() async {
    final folder = directory!;
    final device = apps.deviceName(folder);
    if (device.error) {
      notices.error(device.errorMessage);
      return;
    }
    final result = await brokers.addLogin(
      folder,
      name,
      'devices/${device.data}/#',
    );
    if (result.error) {
      notices.error(result.errorMessage);
      return;
    }
    added = (name: name, password: result.data!);
    _addedIn = folder;
    stale = running;
  });

  void removeLogin(String name) {
    final result = brokers.removeLogin(directory!, name);
    if (result.error) notices.error(result.errorMessage);
    if (added?.name == name) added = null;
    stale = running;
    notifyListeners();
  }

  Future<void> makeCertificates(
    BrokerSettings settings, {
    bool newAuthority = false,
  }) => _work(() async {
    if (!save(settings)) return;
    final result = await brokers.makeCertificates(
      directory!,
      settings.host,
      newAuthority: newAuthority,
    );
    if (result.error) {
      notices.error(result.errorMessage);
      return;
    }
    stale = running;
    notices.success('Certificates made for ${settings.host}.');
  });

  /// Writes the added login and this broker into the Connection tab.
  void useForBoard(BrokerSettings settings) {
    final folder = directory!;
    final login = added!;
    final secure = settings.mqttsPort.isNotEmpty;
    final port = secure ? settings.mqttsPort : settings.tcpPort;
    final certificate = authority;
    if (settings.host.isEmpty || port.isEmpty) {
      notices.error('Enter the server name and a board port first.');
      return;
    }
    if (secure && certificate == null) {
      notices.error('Make the certificates first.');
      return;
    }
    final old = connections.load(folder);
    if (old.error) {
      notices.error(old.errorMessage);
      return;
    }
    final result = connections.save(
      folder,
      ConnectionSettings(
        wifiName: old.data!.wifiName,
        wifiPassword: old.data!.wifiPassword,
        host: settings.host,
        port: port,
        secure: secure,
        caCertificate: secure ? certificate! : old.data!.caCertificate,
        username: login.name,
        password: login.password,
      ),
    );
    if (result.error) {
      notices.error(result.errorMessage);
    } else {
      notices.success('Put into the Connection tab. Upload to apply.');
    }
  }

  @override
  void dispose() {
    shell.removeListener(_projectChanged);
    super.dispose();
  }
}
