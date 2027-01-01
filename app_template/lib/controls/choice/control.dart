import 'package:state_shell/material.dart';
import 'package:app_template/controls/kit.dart';
import 'package:app_template/mqtt/broker_connection.dart';
import 'package:app_template/screen.dart';

/// One of up to four words.
class ControlView extends StatelessWidget {
  const ControlView(this.control, this.broker, {super.key});

  final Control control;
  final BrokerConnection broker;

  @override
  Widget build(BuildContext context) {
    final value = broker.values[control.id];
    return ControlTile(
      label: control.label,
      icon: controlIcon(control.settings['icon']),
      children: [
        Wrap(
          spacing: 6,
          runSpacing: 6,
          children: [
            for (var i = 1; i <= 4; i++)
              if (control.text('option$i', '') case final option
                  when option.isNotEmpty)
                ChoiceChip(
                  label: Text(option),
                  selected: value == option,
                  onSelected: (_) =>
                      broker.send(control.id, option, retain: true),
                ),
          ],
        ),
      ],
    );
  }
}
