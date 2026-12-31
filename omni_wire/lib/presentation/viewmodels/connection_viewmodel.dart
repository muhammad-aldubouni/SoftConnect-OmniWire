import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:omni_wire/domain/entities/connection_settings.dart';
import 'package:omni_wire/presentation/viewmodels/ide_shell_viewmodel.dart';
import 'package:omni_wire/presentation/viewmodels/notifications_viewmodel.dart';
import 'package:omni_wire/services/connection/connection_service.dart';
import 'package:omni_wire/services/project/project_servcie.dart';

/// Where the board of the open project connects.
class ConnectionViewmodel extends ChangeNotifier {
  ConnectionViewmodel(
    this.shell,
    this.projects,
    this.connections,
    this.notices, {
    this.onSaved,
  }) {
    shell.addListener(notifyListeners);
  }

  final IdeShellViewmodel shell;
  final ProjectServcie projects;
  final ConnectionService connections;
  final NotificationsViewmodel notices;

  /// Sets the broker up to match what was saved.
  final Future<void> Function(String folder)? onSaved;

  String? get directory => projects.projectDirectory;

  ConnectionSettings load() {
    final folder = directory;
    if (folder == null) return const ConnectionSettings();
    final result = connections.load(folder);
    if (result.error) notices.error(result.errorMessage);
    return result.data ?? const ConnectionSettings();
  }

  void save(ConnectionSettings settings) {
    final folder = directory;
    if (folder == null) return;
    final result = connections.save(folder, settings);
    if (result.error) {
      notices.error(result.errorMessage);
    } else if (!settings.custom) {
      if (settings.wifiName.isEmpty) {
        notices.info('Saved. Before you upload: Enter the Wi-Fi name.');
      } else {
        notices.success('Saved. Upload to the board to connect it.');
      }
      unawaited(onSaved?.call(folder));
    } else if (settings.problem case final problem?) {
      notices.info('Saved. Before you upload: $problem');
    } else {
      notices.success('Connection saved.');
      unawaited(onSaved?.call(folder));
    }
  }

  Future<List<String>> addresses() => localAddresses();

  @override
  void dispose() {
    shell.removeListener(notifyListeners);
    super.dispose();
  }
}

/// This computer's addresses on its networks, for a broker running here.
Future<List<String>> localAddresses() async => [
  for (final network in await NetworkInterface.list(
    type: InternetAddressType.IPv4,
  ))
    // Not the bridges of Docker and virtual machines.
    if (!RegExp('^(docker|br-|veth|virbr|vmnet)').hasMatch(network.name))
      for (final address in network.addresses) address.address,
];
