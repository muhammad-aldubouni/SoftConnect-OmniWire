import 'package:flutter/material.dart';
import 'package:omni_wire/core/services/app_preview_bridge_api.dart';
import 'app_builder_controls.dart';
import 'app_builder_theme.dart';

Widget buildPreview() => const CosmicHomeApp();

class CosmicHomeApp extends StatefulWidget {
  const CosmicHomeApp({super.key});

  final List<String> _roomsList = const [
    "All Devices",
    "Living Room",
    "Bedroom",
    "Kitchen",
    "Yard",
  ];
  @override
  State<CosmicHomeApp> createState() => _CosmicHomeAppState();
}

class _CosmicHomeAppState extends State<CosmicHomeApp> {
  bool _isDark = false;
  int _tabSelectorIndex = 0;
  int _activeSceneIndex = 1;
  // "Welcome Back Scenario" active initially
  bool _acState = true;
  bool _lightState = true;
  bool _cameraState = true;
  bool _tvState = false;
  double _slider = 0.0;

  void _toggleTheme() {
    setState(() {
      _isDark = !_isDark;
      AppBuilderTheme.isDarkMode = _isDark;
    });
  }

  @override
  Widget build(BuildContext context) {
    final isDark = _isDark;

    // Calculate dynamic power attributes depending on switch levels
    double loadFactor = 0.15;
    int activeCount = 0;

    if (_acState) {
      loadFactor += 0.40;
      activeCount++;
    }
    if (_lightState) {
      loadFactor += 0.15;
      activeCount++;
    }
    if (_cameraState) {
      loadFactor += 0.10;
      activeCount++;
    }
    if (_tvState) {
      loadFactor += 0.20;
      activeCount++;
    }

    return MaterialApp(
      theme: isDark
          ? ThemeData(
              brightness: Brightness.dark,
              scaffoldBackgroundColor: const Color(0xFF090A15),
              primaryColor: const Color(0xFF8B5CF6),
            )
          : ThemeData(
              brightness: Brightness.light,
              scaffoldBackgroundColor: const Color(0xFFF5F7FB),
              primaryColor: const Color(0xFF2563EB),
            ),
      home: previewAnimatedShimmer(
        Scaffold(
          backgroundColor: Color(GradientHomeTheme.getBgValue(context)),
          appBar: AppBar(
            backgroundColor: Color(GradientHomeTheme.getCardValue(context)),
            elevation: 12,
            scrolledUnderElevation: 0,
            title: previewAppBarTitle(),
            actions: [
              IconButton(
                onPressed: _toggleTheme,
                icon: previewThemeIcon(isDark),
              ),
              previewProfileAvatar(),
            ],
          ),
          body: SafeArea(
            child: ListView(
              padding: const EdgeInsets.all(18.0),
              children: [
                // Master System Overview Panel
                SystemOverviewCard(
                  activeCount: activeCount,
                  totalCount: 4,
                  loadFactor: loadFactor,
                ),
                const SizedBox(height: 18),

                // Horizontal Room Selector Toolbar
                TabsSelector(
                  rooms: widget._roomsList,
                  selectedIndex: _tabSelectorIndex,
                  onRoomSelected: (idx) {
                    setState(() {
                      _tabSelectorIndex = idx;
                    });
                  },
                ),

                const SizedBox(height: 18),

                const SizedBox(height: 10),

                previewResponsiveGrid([
                  EnergyManagementCard(
                    totalPower: "${(loadFactor * 2.8).toStringAsFixed(2)} kW/h",
                    loadFactor: loadFactor,
                  ),

                  ToggleSmartDeviceCard(
                    name: "Climate Controller",
                    status: "Cooling to 21°C",
                    icon: Icons.ac_unit,
                    isSwitchedOn: _acState,
                    onToggle: (val) => setState(() => _acState = val),
                  ),
                  ToggleSmartDeviceCard(
                    name: "Smart Ambient Lights",
                    status: "Electric Amethyst Flow",
                    icon: Icons.lightbulb_outline,
                    isSwitchedOn: _lightState,
                    onToggle: (val) => setState(() => _lightState = val),
                  ),
                  ToggleSmartDeviceCard(
                    name: "Home Security Sentinel",
                    status: "Surveillance Active",
                    icon: Icons.security,
                    isSwitchedOn: _cameraState,
                    onToggle: (val) => setState(() => _cameraState = val),
                  ),
                  ToggleSmartDeviceCard(
                    name: "Media Station TV",
                    status: "Console Gaming Active",
                    icon: Icons.tv,
                    isSwitchedOn: _tvState,
                    onToggle: (val) => setState(() => _tvState = val),
                  ),

                  SliderSmartDeviceCard(
                    name: "Media Station TV",
                    status: "Console Gaming Active",
                    icon: Icons.tv,
                    isConnected: true,
                    max: 10.0,
                    min: 0.0,
                    value: _slider,
                    onToggle: (val) => setState(() => _slider = val),
                  ),
                ]),
                const SizedBox(height: 24),

                // Fast Automations Section Header
                Text(
                  "QUICK RUN SCENARIOS",
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.bold,
                    color: Color(
                      GradientHomeTheme.getTextSecondaryValue(context),
                    ),
                    letterSpacing: 1.0,
                  ),
                ),
                const SizedBox(height: 10),

                SceneShortcutWidget(
                  title: "Leave Home Automation (Secure Everything)",
                  icon: Icons.exit_to_app,
                  isActive: _activeSceneIndex == 0,
                  onTap: () {
                    setState(() {
                      _activeSceneIndex = 0;
                      _acState = false;
                      _lightState = false;
                      _tvState = false;
                      _cameraState = true;
                    });
                  },
                ),
                SceneShortcutWidget(
                  title: "Welcome Back Scenario (Activate Comfort)",
                  icon: Icons.home,
                  isActive: _activeSceneIndex == 1,
                  onTap: () {
                    setState(() {
                      _activeSceneIndex = 1;
                      _acState = true;
                      _lightState = true;
                      _tvState = true;
                      _cameraState = true;
                    });
                  },
                ),
                const SizedBox(height: 24),
              ],
            ),
          ),
        ),
        isDark,
      ),
    );
  }
}
