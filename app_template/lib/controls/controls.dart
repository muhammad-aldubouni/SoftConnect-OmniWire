import 'package:state_shell/material.dart';
import 'package:app_template/controls/registry.dart';
import 'package:app_template/mqtt/broker_connection.dart';
import 'package:app_template/screen.dart';

export 'package:app_template/controls/kit.dart' show controlIcons;

/// Draws one control from screen.json, with the widget of its kind.
class ControlCard extends StatelessWidget {
  const ControlCard({super.key, required this.control, required this.broker});

  final Control control;
  final BrokerConnection broker;

  // Offline, a control would show something that was never sent.
  @override
  Widget build(BuildContext context) {
    final online = broker.status == BrokerStatus.online;
    final view = controlViews[control.type];
    return IgnorePointer(
      ignoring: !online,
      child: Opacity(
        opacity: online ? 1 : 0.5,
        child: view == null
            ? Text('Unknown control type: ${control.type}')
            : view(control, broker),
      ),
    );
  }
}
