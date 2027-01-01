import 'dart:async';

import 'package:state_shell/material.dart';
import 'package:app_template/controls/kit.dart';
import 'package:app_template/mqtt/broker_connection.dart';
import 'package:app_template/screen.dart';
import 'package:app_template/theme/theme.dart';

/// Sends one value when tapped.
class ControlView extends StatefulWidget {
  const ControlView(this.control, this.broker, {super.key});

  final Control control;
  final BrokerConnection broker;

  @override
  State<ControlView> createState() => _ControlViewState();
}

class _ControlViewState extends State<ControlView> {
  /// Lights the button for a moment, to show that the press was taken.
  bool _pressed = false;
  Timer? _release;

  @override
  void dispose() {
    _release?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final control = widget.control;
    return SceneShortcutWidget(
      title: control.label,
      icon: controlIcon(control.settings['icon']),
      isActive: _pressed,
      onTap: () {
        widget.broker.send(
          control.id,
          control.text('value', '1'),
          retain: false,
        );
        _release?.cancel();
        _release = Timer(
          const Duration(milliseconds: 300),
          () => setState(() => _pressed = false),
        );
        setState(() => _pressed = true);
      },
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
