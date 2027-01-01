import 'package:state_shell/material.dart';
import 'package:app_template/controls/kit.dart';
import 'package:app_template/mqtt/broker_connection.dart';
import 'package:app_template/screen.dart';
import 'package:app_template/theme/theme.dart';

/// A number changed one step at a time.
class ControlView extends StatelessWidget {
  const ControlView(this.control, this.broker, {super.key});

  final Control control;
  final BrokerConnection broker;

  @override
  Widget build(BuildContext context) {
    final min = control.number('min', 0);
    var max = control.number('max', 100);
    if (max <= min) max = min + 1;
    var step = control.number('step', 1);
    if (step <= 0) step = 1;
    final value = broker.values[control.id];
    final current = (double.tryParse(value ?? '') ?? min).clamp(min, max);
    void set(double next) => broker.send(
      control.id,
      formatValue(next.clamp(min, max)),
      retain: true,
    );
    return ControlTile(
      label: control.label,
      icon: controlIcon(control.settings['icon']),
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            IconButton.filledTonal(
              tooltip: 'Less',
              onPressed: () => set(current - step),
              icon: const Icon(Icons.remove),
            ),
            // Shrinks rather than overflows in a narrow card.
            Expanded(
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(
                  formatValue(current),
                  style: TextStyle(
                    fontSize: 24,
                    fontWeight: FontWeight.bold,
                    color: GradientHomeTheme.getTextPrimary(context),
                  ),
                ),
              ),
            ),
            IconButton.filledTonal(
              tooltip: 'More',
              onPressed: () => set(current + step),
              icon: const Icon(Icons.add),
            ),
          ],
        ),
      ],
    );
  }
}
