import 'package:flutter/material.dart';
import 'package:omni_wire/core/services/app_preview_bridge_api.dart';
import 'app_builder_theme.dart';

class GradientHomeTheme {
  GradientHomeTheme._();

  static const int darkBg = 0xFF090A15;
  static const int darkCard = 0xFF131726;
  static const int darkBorder = 0xFF20263F;
  static const int darkTextPrimary = 0xFFF8FAFC;
  static const int darkTextSecondary = 0xFF94A3B8;
  static const int lightBg = 0xFFF5F7FB;
  static const int lightCard = 0xFFFFFFFF;
  static const int lightBorder = 0xFFE2E8F0;
  static const int lightTextPrimary = 0xFF0F172A;
  static const int lightTextSecondary = 0xFF475569;

  static bool isDark(BuildContext context) => AppBuilderTheme.isDarkMode;

  static int getBgValue(BuildContext context) =>
      isDark(context) ? darkBg : lightBg;
  static int getCardValue(BuildContext context) =>
      isDark(context) ? darkCard : lightCard;
  static int getBorderValue(BuildContext context) =>
      isDark(context) ? darkBorder : lightBorder;
  static int getTextPrimaryValue(BuildContext context) =>
      isDark(context) ? darkTextPrimary : lightTextPrimary;
  static int getTextSecondaryValue(BuildContext context) =>
      isDark(context) ? darkTextSecondary : lightTextSecondary;
  static int getPrimaryColorValue(BuildContext context) =>
      isDark(context) ? 0xFF5B3AED : 0xFF4F46E5;
}

class SystemOverviewCard extends StatelessWidget {
  const SystemOverviewCard({
    super.key,
    required this.activeCount,
    required this.totalCount,
    required this.loadFactor,
  });

  final int activeCount;
  final int totalCount;
  final double loadFactor;

  @override
  Widget build(BuildContext context) =>
      previewNativeSystemOverview(activeCount, totalCount, loadFactor);
}

class ToggleSmartDeviceCard extends StatelessWidget {
  const ToggleSmartDeviceCard({
    super.key,
    required this.name,
    required this.status,
    required this.icon,
    required this.isSwitchedOn,
    required this.onToggle,
  });

  final String name;
  final String status;
  final IconData icon;
  final bool isSwitchedOn;
  final Function(bool) onToggle;

  @override
  Widget build(BuildContext context) =>
      previewNativeToggleCard(name, status, icon, isSwitchedOn, onToggle);
}

class SliderSmartDeviceCard extends StatelessWidget {
  const SliderSmartDeviceCard({
    super.key,
    required this.name,
    required this.status,
    required this.value,
    required this.max,
    required this.min,
    required this.icon,
    required this.isConnected,
    required this.onToggle,
  });

  final String name;
  final String status;
  final double max;
  final double min;
  final IconData icon;
  final double value;
  final bool isConnected;
  final Function(double) onToggle;

  @override
  Widget build(BuildContext context) {
    return previewNativeSliderCard(
      name,
      status,
      value,
      max,
      min,
      icon,
      isConnected,
      onToggle,
    );
  }
}

class EnergyManagementCard extends StatelessWidget {
  const EnergyManagementCard({
    super.key,
    required this.totalPower,
    required this.loadFactor,
  });

  final String totalPower;
  final double loadFactor;

  @override
  Widget build(BuildContext context) =>
      previewNativeEnergyManagement(totalPower, loadFactor);
}

class TabsSelector extends StatelessWidget {
  const TabsSelector({
    super.key,
    required this.rooms,
    required this.selectedIndex,
    required this.onRoomSelected,
  });

  final List<String> rooms;
  final int selectedIndex;
  final Function(int) onRoomSelected;

  @override
  Widget build(BuildContext context) =>
      previewNativeTabsSelector(rooms, selectedIndex, onRoomSelected);
}

class SceneShortcutWidget extends StatelessWidget {
  const SceneShortcutWidget({
    super.key,
    required this.title,
    required this.icon,
    required this.isActive,
    required this.onTap,
  });

  final String title;
  final IconData icon;
  final bool isActive;
  final Function() onTap;

  @override
  Widget build(BuildContext context) =>
      previewNativeSceneShortcut(title, icon, isActive, onTap);
}
