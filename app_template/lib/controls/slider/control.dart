import 'package:state_shell/material.dart';
import 'package:app_template/controls/kit.dart';
import 'package:app_template/mqtt/broker_connection.dart';
import 'package:app_template/screen.dart';
import 'package:app_template/theme/theme.dart';

/// A number between two ends, dragged.
class ControlView extends StatefulWidget {
  const ControlView(this.control, this.broker, {super.key});

  final Control control;
  final BrokerConnection broker;

  @override
  State<ControlView> createState() => _ControlViewState();
}

class _ControlViewState extends State<ControlView> {
  /// The slider position while it is being dragged.
  double? _dragged;

  @override
  Widget build(BuildContext context) {
    final control = widget.control;
    final broker = widget.broker;
    final min = control.number('min', 0);
    var max = control.number('max', 100);
    if (max <= min) max = min + 1;
    final step = control.number('step', 1);
    final steps = step > 0 ? ((max - min) / step).round() : 0;
    final value = broker.values[control.id];
    final shown = (_dragged ?? double.tryParse(value ?? '') ?? min).clamp(
      min,
      max,
    );
    return SliderSmartDeviceCard(
      name: control.label,
      status: formatValue(shown),
      icon: controlIcon(control.settings['icon']),
      min: min,
      max: max,
      value: shown,
      divisions: steps > 0 ? steps : null,
      isConnected: broker.status == BrokerStatus.online,
      onToggle: (next) => setState(() => _dragged = next),
      // Sent on release, not for every position passed on the way.
      onDone: (next) {
        broker.send(control.id, formatValue(next), retain: true);
        setState(() => _dragged = null);
      },
    );
  }
}

class SliderSmartDeviceCard extends StatelessWidget {
  final String name;
  final String status;
  final double max;
  final double min;
  final IconData icon;
  final double value;
  final bool isConnected;
  final ValueChanged<double> onToggle;
  final ValueChanged<double> onDone;
  final int? divisions;

  const SliderSmartDeviceCard({
    super.key,
    required this.name,
    required this.status,
    required this.icon,
    required this.value,
    required this.max,
    required this.min,
    required this.isConnected,
    required this.onToggle,
    required this.onDone,
    this.divisions,
  });

  @override
  Widget build(BuildContext context) {
    final textSecondary = GradientHomeTheme.getTextSecondary(context);
    final isDark = GradientHomeTheme.isDark(context);

    // Dynamic glow background and switch theme adaptation
    final activeBgColors = GradientHomeTheme.getActiveGlowGradient(context);
    final primaryGradient = GradientHomeTheme.getPrimaryGradient(context);

    return GradientHomeCard(
      gradientColors: isConnected ? activeBgColors : null,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: isConnected
                      ? (isDark
                            ? const Color.fromARGB(255, 190, 202, 251)
                            : const Color.fromARGB(255, 255, 255, 255))
                      : Colors.transparent,
                  shape: BoxShape.circle,
                ),
                child: ShaderMask(
                  shaderCallback: (bounds) => LinearGradient(
                    colors: isConnected
                        ? primaryGradient
                        : [textSecondary, textSecondary],
                  ).createShader(bounds),
                  child: Icon(icon, size: 26, color: Colors.white),
                ),
              ),
              const SizedBox(height: 8),
            ],
          ),

          Slider(
            inactiveColor: const Color.fromARGB(
              255,
              74,
              67,
              94,
            ).withValues(alpha: isDark ? 0.4 : 0.25),
            label: value.toString(),
            showValueIndicator: .onDrag,
            activeColor: isDark
                ? const Color.fromARGB(255, 96, 107, 255)
                : const Color(0xFF4F46E5),
            thumbColor: isDark
                ? const Color.fromARGB(255, 96, 107, 255)
                : const Color(0xFF4F46E5),
            divisions: divisions,
            max: max,
            min: min,
            value: value,

            onChanged: onToggle,
            onChangeEnd: onDone,
          ),

          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                name,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.bold,
                  color: GradientHomeTheme.getTextPrimary(context),
                  letterSpacing: -0.2,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                isConnected ? status : "Disconnected",
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: isConnected ? FontWeight.w600 : FontWeight.normal,
                  color: isConnected ? const Color(0xFF8B5CF6) : textSecondary,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
