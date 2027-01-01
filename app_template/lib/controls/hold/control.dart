import 'package:state_shell/material.dart';
import 'package:app_template/controls/kit.dart';
import 'package:app_template/mqtt/broker_connection.dart';
import 'package:app_template/screen.dart';
import 'package:app_template/theme/theme.dart';

/// On for as long as it is pressed.
class ControlView extends StatefulWidget {
  const ControlView(this.control, this.broker, {super.key});

  final Control control;
  final BrokerConnection broker;

  @override
  State<ControlView> createState() => _ControlViewState();
}

class _ControlViewState extends State<ControlView> {
  bool _held = false;

  void _hold(bool held) {
    if (held == _held) return;
    _held = held;
    final control = widget.control;
    widget.broker.send(
      control.id,
      held ? control.text('on', '1') : control.text('off', '0'),
      // Not retained: a board that restarts must not think it is still held.
      retain: false,
    );
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    // Leaving the room while pressing must still release.
    if (_held) {
      widget.broker.send(
        widget.control.id,
        widget.control.text('off', '0'),
        retain: false,
      );
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final control = widget.control;
    return Listener(
      onPointerDown: (_) => _hold(true),
      onPointerUp: (_) => _hold(false),
      onPointerCancel: (_) => _hold(false),
      child: GradientHomeCard(
        gradientColors: _held
            ? GradientHomeTheme.getActiveGlowGradient(context)
            : null,
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          spacing: 8,
          children: [
            Icon(
              controlIcon(control.settings['icon']),
              size: 36,
              color: const Color(0xFF8B5CF6),
            ),
            Text(
              control.label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontWeight: FontWeight.bold,
                color: GradientHomeTheme.getTextPrimary(context),
              ),
            ),
            Text(
              _held ? 'Holding' : 'Press and hold',
              style: TextStyle(
                fontSize: 12,
                color: GradientHomeTheme.getTextSecondary(context),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
