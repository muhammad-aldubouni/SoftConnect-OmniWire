import 'dart:async';

import 'package:state_shell/material.dart';
import 'package:app_template/mqtt/broker_connection.dart';
import 'package:app_template/screen.dart';
import 'package:app_template/theme/theme.dart';

/// Named icons for controls. A fixed list, so release builds keep them.
const controlIcons = {
  'light': Icons.lightbulb_outline,
  'fan': Icons.air,
  'power': Icons.power_settings_new,
  'lock': Icons.lock_outline,
  'window': Icons.window_outlined,
  'heat': Icons.thermostat,
  'water': Icons.water_drop_outlined,
  'tv': Icons.tv,
  'music': Icons.music_note_outlined,
  'door': Icons.door_front_door_outlined,
  'garage': Icons.garage_outlined,
  'bed': Icons.bed_outlined,
  'kitchen': Icons.kitchen_outlined,
  'camera': Icons.videocam_outlined,
  'bell': Icons.notifications_outlined,
  'home': Icons.home_outlined,
  'sun': Icons.wb_sunny_outlined,
};

/// Draws one control from screen.json and sends what the user does with it.
class ControlCard extends StatefulWidget {
  const ControlCard({super.key, required this.control, required this.broker});

  final Control control;
  final BrokerConnection broker;

  @override
  State<ControlCard> createState() => _ControlCardState();
}

class _ControlCardState extends State<ControlCard> {
  /// The slider position while it is being dragged.
  double? _dragged;

  /// Lights a button for a moment, to show that the press was taken.
  bool _pressed = false;
  Timer? _release;

  /// A hold control is being pressed.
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
    _release?.cancel();
    super.dispose();
  }

  // Offline, a control would show something that was never sent.
  @override
  Widget build(BuildContext context) {
    final online = widget.broker.status == BrokerStatus.online;
    return IgnorePointer(
      ignoring: !online,
      child: Opacity(opacity: online ? 1 : 0.5, child: _card()),
    );
  }

  Widget _card() {
    final control = widget.control;
    final broker = widget.broker;
    final icon = controlIcons[control.settings['icon']] ?? Icons.tune;
    final value = broker.values[control.id];

    switch (control.type) {
      case 'switch':
        final on = control.text('on', '1');
        return ToggleSmartDeviceCard(
          name: control.label,
          status: 'On',
          icon: icon,
          isSwitchedOn: value == on,
          onToggle: (isOn) => broker.send(
            control.id,
            isOn ? on : control.text('off', '0'),
            retain: true,
          ),
        );
      case 'slider':
        final min = control.number('min', 0);
        var max = control.number('max', 100);
        if (max <= min) max = min + 1;
        final step = control.number('step', 1);
        final steps = step > 0 ? ((max - min) / step).round() : 0;
        final shown = (_dragged ?? double.tryParse(value ?? '') ?? min).clamp(
          min,
          max,
        );
        return SliderSmartDeviceCard(
          name: control.label,
          status: _format(shown),
          icon: icon,
          min: min,
          max: max,
          value: shown,
          divisions: steps > 0 ? steps : null,
          isConnected: broker.status == BrokerStatus.online,
          onToggle: (next) => setState(() => _dragged = next),
          // Sent on release, not for every position passed on the way.
          onDone: (next) {
            broker.send(control.id, _format(next), retain: true);
            setState(() => _dragged = null);
          },
        );
      case 'button':
        return SceneShortcutWidget(
          title: control.label,
          icon: icon,
          isActive: _pressed,
          onTap: () {
            broker.send(control.id, control.text('value', '1'), retain: false);
            _release?.cancel();
            _release = Timer(
              const Duration(milliseconds: 300),
              () => setState(() => _pressed = false),
            );
            setState(() => _pressed = true);
          },
        );
      case 'stepper':
        final min = control.number('min', 0);
        var max = control.number('max', 100);
        if (max <= min) max = min + 1;
        var step = control.number('step', 1);
        if (step <= 0) step = 1;
        final current = (double.tryParse(value ?? '') ?? min).clamp(min, max);
        void set(double next) => broker.send(
          control.id,
          _format(next.clamp(min, max)),
          retain: true,
        );
        return _tile(control.label, icon, [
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
                    _format(current),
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
        ]);
      case 'choice':
        return _tile(control.label, icon, [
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
        ]);
      case 'hold':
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
                Icon(icon, size: 36, color: const Color(0xFF8B5CF6)),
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
      default:
        return Text('Unknown control type: ${control.type}');
    }
  }

  /// A card with the control's name, and [body] under it.
  Widget _tile(String label, IconData icon, List<Widget> body) =>
      GradientHomeCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: 10,
          children: [
            Row(
              spacing: 8,
              children: [
                Icon(icon, size: 24, color: const Color(0xFF8B5CF6)),
                Expanded(
                  child: Text(
                    label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontWeight: FontWeight.bold,
                      color: GradientHomeTheme.getTextPrimary(context),
                    ),
                  ),
                ),
              ],
            ),
            // Scrolls when the choices do not fit a small card.
            Expanded(
              child: SingleChildScrollView(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: body,
                ),
              ),
            ),
          ],
        ),
      );

  String _format(double value) => value == value.roundToDouble()
      ? value.round().toString()
      : value.toStringAsFixed(2);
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

/// Instant-activation scene triggers showcasing active blue-purple transitions.
class SceneShortcutWidget extends StatelessWidget {
  final String title;
  final IconData icon;
  final bool isActive;
  final VoidCallback onTap;

  const SceneShortcutWidget({
    super.key,
    required this.title,
    required this.icon,
    required this.isActive,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 250),
        margin: const EdgeInsets.symmetric(vertical: 4),
        padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
        decoration: BoxDecoration(
          gradient: isActive
              ? LinearGradient(
                  colors: GradientHomeTheme.getPrimaryGradient(context),
                )
              : null,
          color: isActive ? null : GradientHomeTheme.getCard(context),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color: isActive
                ? Colors.transparent
                : GradientHomeTheme.getBorder(context),
            width: 1.2,
          ),
          boxShadow: isActive && !GradientHomeTheme.isDark(context)
              ? [
                  BoxShadow(
                    color: const Color(0xFF4F46E5).withValues(alpha: 0.12),
                    blurRadius: 12,
                    offset: const Offset(0, 4),
                  ),
                ]
              : null,
        ),
        child: Row(
          children: [
            Icon(
              icon,
              color: isActive ? Colors.white : const Color(0xFF8B5CF6),
              size: 22,
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Text(
                title,
                style: TextStyle(
                  fontWeight: FontWeight.bold,
                  fontSize: 13,
                  color: isActive
                      ? Colors.white
                      : GradientHomeTheme.getTextPrimary(context),
                ),
              ),
            ),
            Icon(
              Icons.chevron_right,
              color: isActive
                  ? Colors.white70
                  : GradientHomeTheme.getTextSecondary(context),
              size: 18,
            ),
          ],
        ),
      ),
    );
  }
}
