import 'package:state_shell/material.dart';
import 'package:app_template/theme/theme.dart';

/// What the controls share.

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

/// The icon chosen for a control.
IconData controlIcon(String? name) => controlIcons[name] ?? Icons.tune;

/// A number as it is shown and sent.
String formatValue(double value) => value == value.roundToDouble()
    ? value.round().toString()
    : value.toStringAsFixed(2);

/// A card with the control's name, and [children] under it.
class ControlTile extends StatelessWidget {
  const ControlTile({
    super.key,
    required this.label,
    required this.icon,
    required this.children,
  });

  final String label;
  final IconData icon;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) => GradientHomeCard(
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
        // Scrolls when the content does not fit a small card.
        Expanded(
          child: SingleChildScrollView(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: children,
            ),
          ),
        ),
      ],
    ),
  );
}
