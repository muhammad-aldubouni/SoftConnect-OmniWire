import 'package:state_shell/material.dart';
import 'package:app_template/controls/kit.dart';
import 'package:app_template/mqtt/broker_connection.dart';
import 'package:app_template/screen.dart';
import 'package:app_template/theme/theme.dart';

/// On or off.
class ControlView extends StatelessWidget {
  const ControlView(this.control, this.broker, {super.key});

  final Control control;
  final BrokerConnection broker;

  @override
  Widget build(BuildContext context) {
    final on = control.text('on', '1');
    return ToggleSmartDeviceCard(
      name: control.label,
      status: 'On',
      icon: controlIcon(control.settings['icon']),
      isSwitchedOn: broker.values[control.id] == on,
      onToggle: (isOn) => broker.send(
        control.id,
        isOn ? on : control.text('off', '0'),
        retain: true,
      ),
    );
  }
}

/// An interactive smart utility card matching Tuya controls with custom blue-purple glow effects.
class ToggleSmartDeviceCard extends StatelessWidget {
  final String name;
  final String status;
  final IconData icon;
  final bool isSwitchedOn;
  final ValueChanged<bool> onToggle;

  const ToggleSmartDeviceCard({
    super.key,
    required this.name,
    required this.status,
    required this.icon,
    required this.isSwitchedOn,
    required this.onToggle,
  });

  @override
  Widget build(BuildContext context) {
    final textSecondary = GradientHomeTheme.getTextSecondary(context);
    final isDark = GradientHomeTheme.isDark(context);

    // Dynamic glow background and switch theme adaptation
    final activeBgColors = GradientHomeTheme.getActiveGlowGradient(context);
    final primaryGradient = GradientHomeTheme.getPrimaryGradient(context);

    return GradientHomeCard(
      gradientColors: isSwitchedOn ? activeBgColors : null,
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
                  color: isSwitchedOn
                      ? (isDark
                            ? const Color.fromARGB(255, 190, 202, 251)
                            : const Color.fromARGB(255, 255, 255, 255))
                      : Colors.transparent,
                  shape: BoxShape.circle,
                ),
                child: ShaderMask(
                  shaderCallback: (bounds) => LinearGradient(
                    colors: isSwitchedOn
                        ? primaryGradient
                        : [textSecondary, textSecondary],
                  ).createShader(bounds),
                  child: Icon(icon, size: 26, color: Colors.white),
                ),
              ),
              Switch(
                value: isSwitchedOn,
                activeTrackColor: const Color.fromARGB(
                  255,
                  74,
                  67,
                  94,
                ).withValues(alpha: isDark ? 0.4 : 0.25),

                activeThumbColor: isDark
                    ? const Color.fromARGB(255, 96, 107, 255)
                    : const Color(0xFF4F46E5),

                onChanged: onToggle,
              ),
            ],
          ),
          const SizedBox(height: 8),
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
                isSwitchedOn ? status : "Inactive",
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: isSwitchedOn
                      ? FontWeight.w600
                      : FontWeight.normal,
                  color: isSwitchedOn ? const Color(0xFF8B5CF6) : textSecondary,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
