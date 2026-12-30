import 'package:mqtt_client/mqtt_client.dart';
import 'package:mqtt_client/mqtt_server_client.dart';

MqttClient createClient(String url, String clientId, int port) =>
    MqttServerClient.withPort(url, clientId, port)..useWebSocket = true;
