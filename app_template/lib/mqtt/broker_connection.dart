import 'dart:async';
import 'dart:convert';
import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:mqtt_client/mqtt_client.dart';
import 'package:app_template/mqtt/client_io.dart'
    if (dart.library.js_interop) 'package:app_template/mqtt/client_web.dart';

enum BrokerStatus { offline, connecting, online }

/// The app's link to the MQTT broker, over WebSocket on every platform.
class BrokerConnection extends ChangeNotifier {
  BrokerConnection(this.device);

  final String device;

  BrokerStatus status = BrokerStatus.offline;

  /// Why the last attempt, or the topic permission, failed.
  String? error;

  /// The last value of each control id, from this app or the broker.
  final Map<String, String> values = {};

  MqttClient? _client;
  StreamSubscription<Object?>? _messages;

  String get _prefix => 'devices/$device/';

  /// [address] looks like `ws://host:8083` or `wss://host:8884`.
  Future<bool> connect(String address, String username, String password) async {
    disconnect();
    final uri = Uri.tryParse(address.trim());
    if (uri == null ||
        !uri.isScheme('ws') && !uri.isScheme('wss') ||
        uri.host.isEmpty ||
        !uri.hasPort) {
      return _fail('Use an address like ws://192.168.1.10:8083');
    }
    status = BrokerStatus.connecting;
    error = null;
    notifyListeners();

    // Random, so the preview and a phone do not disconnect each other.
    final id = 'app-${Random().nextInt(1 << 30)}';
    final client = createClient('${uri.scheme}://${uri.host}', id, uri.port)
      ..setProtocolV311()
      ..websocketProtocols = ['mqtt']
      ..keepAlivePeriod = 30
      ..logging(on: false);
    _client = client;
    client.onConnected = () => _setStatus(client, BrokerStatus.online);
    client.onDisconnected = () => _setStatus(client, BrokerStatus.offline);
    client.onAutoReconnect = () => _setStatus(client, BrokerStatus.connecting);
    client.onAutoReconnected = () => _setStatus(client, BrokerStatus.online);
    client.onSubscribeFail = (_) {
      error = '"$username" may not use $_prefix# on this broker.';
      notifyListeners();
    };

    try {
      // A firewalled address would otherwise keep trying for minutes.
      await client
          .connect(username.trim(), password)
          .timeout(const Duration(seconds: 15));
    } catch (_) {
      final refused = client.connectionStatus?.returnCode;
      client.disconnect();
      return _fail(
        refused == MqttConnectReturnCode.badUsernameOrPassword ||
                refused == MqttConnectReturnCode.notAuthorized
            ? 'Wrong username or password.'
            : 'Could not reach the broker at $address',
      );
    }
    // Only now: with it on, a failed first connect would not throw.
    client.autoReconnect = true;
    client.resubscribeOnAutoReconnect = true;
    client.subscribe('$_prefix#', MqttQos.atLeastOnce);
    _messages = client.updates?.listen((received) {
      for (final message in received) {
        final payload = (message.payload as MqttPublishMessage).payload.message;
        values[message.topic.substring(_prefix.length)] = utf8.decode(
          payload,
          allowMalformed: true,
        );
      }
      notifyListeners();
    });
    _setStatus(client, BrokerStatus.online);
    return true;
  }

  /// Sends a control's value. A retained value is given to the board again when
  /// it reconnects, which suits states but not button presses.
  void send(String id, String value, {required bool retain}) {
    final client = _client;
    if (client == null || status != BrokerStatus.online) return;
    final payload = MqttClientPayloadBuilder()..addUTF8String(value);
    client.publishMessage(
      '$_prefix$id',
      MqttQos.atLeastOnce,
      payload.payload!,
      retain: retain,
    );
    values[id] = value;
    notifyListeners();
  }

  void disconnect() {
    _messages?.cancel();
    _messages = null;
    final client = _client;
    _client = null;
    client?.autoReconnect = false;
    client?.disconnect();
    values.clear();
    status = BrokerStatus.offline;
  }

  void _setStatus(MqttClient client, BrokerStatus next) {
    if (client != _client) return; // a late call from an old connection
    status = next;
    notifyListeners();
  }

  bool _fail(String message) {
    _client = null;
    status = BrokerStatus.offline;
    error = message;
    notifyListeners();
    return false;
  }
}
