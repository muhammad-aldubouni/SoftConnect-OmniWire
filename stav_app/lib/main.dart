import 'package:state_shell/material.dart';
import 'package:state_shell/state_shell.dart';
import 'package:stav_app/theme/theme.dart';

App app = const App();

void main() {
  app.lightTheme = GradientHomeTheme.lightTheme;
  app.darkTheme = GradientHomeTheme.darkTheme;
  app.run(
    appRoot: () => MaterialApp(
      theme: appTheme(),
      home: const CosmicHomeApp()
          .animate(onComplete: (controller) => controller.repeat(reverse: true))
          .shimmer(
            duration: 14.seconds,
            color: app.currentTheme == "light"
                ? const Color.fromARGB(62, 218, 225, 240)
                : const Color.fromARGB(36, 0, 0, 0),
          ),
    ),
  );
  app.useSystemTheme();
}

final List<String> _roomsList = [
  "All Devices",
  "Living Room",
  "Bedroom",
  "Kitchen",
  "Yard",
];

class CosmicHomeApp extends StatefulWidget {
  const CosmicHomeApp({super.key});

  @override
  State<CosmicHomeApp> createState() => _CosmicHomeAppState();
}

class _CosmicHomeAppState extends State<CosmicHomeApp> {
  final _tabSelectorIndex = 0.toNotifier<int>();
  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Scaffold(
      backgroundColor: GradientHomeTheme.getBg(context),
      appBar: AppBar(
        backgroundColor: GradientHomeTheme.getCard(context),
        elevation: 12,
        scrolledUnderElevation: 0,
        title: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  colors: GradientHomeTheme.getPrimaryGradient(context),
                ),
                shape: BoxShape.circle,
              ),
              child: const Icon(
                Icons.auto_awesome_mosaic_rounded,
                color: Colors.white,
                size: 20,
              ),
            ),
            const SizedBox(width: 12),
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  "",
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight
                        .w900, // Replaced FontWeight.black with FontWeight.w900
                    color: GradientHomeTheme.getTextPrimary(context),
                    letterSpacing: -0.3,
                  ),
                ),
              ],
            ),
          ],
        ),
        actions: [
          IconButton(
            onPressed: app.toggleTheme,
            icon: Icon(
              isDark ? Icons.light_mode_outlined : Icons.dark_mode_outlined,
              color: GradientHomeTheme.getTextPrimary(context),
            ),
          ),
        ],
      ),

      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(18.0),
          children: [
            // Master System Overview Panel
            SystemOverviewCard(),
            const SizedBox(height: 18),

            // Horizontal Room Selector Toolbar
            Observer(
              notifier: _tabSelectorIndex,
              builder: () => TabsSelector(
                rooms: _roomsList,
                selectedIndex: _tabSelectorIndex.data,
                onRoomSelected: (idx) {
                  _tabSelectorIndex.update((_) => idx);
                },
              ),
            ),

            const SizedBox(height: 18),

            const SizedBox(height: 10),

            // Responsive Controls Grid layout
            GridView.extent(
              maxCrossAxisExtent: 530,
              mainAxisExtent: 200,
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              childAspectRatio: 1.25,
              crossAxisSpacing: 12,
              mainAxisSpacing: 12,
              children: [
                // controls to be added here
              ],
            ),
            const SizedBox(height: 24),

            // Fast Automations Section Header
            // Text(
            //   "QUICK RUN SCENARIOS",
            //   style: TextStyle(
            //     fontSize: 11,
            //     fontWeight: FontWeight.bold,
            //     color: GradientHomeTheme.getTextSecondary(context),
            //     letterSpacing: 1.0,
            //   ),
            // ),
            // const SizedBox(height: 10),

            // SceneShortcutWidget(
            //   title: "Leave Home Automation (Secure Everything)",
            //   icon: Icons.exit_to_app_rounded,
            //   isActive: _activeSceneIndex == 0,
            //   onTap: () {
            //     setState(() {
            //       _activeSceneIndex = 0;
            //       _acState = false;
            //       _lightState = false;
            //       _tvState = false;
            //       _cameraState = true;
            //     });
            //   },
            // ),
            // SceneShortcutWidget(
            //   title: "Welcome Back Scenario (Activate Comfort)",
            //   icon: Icons.home_rounded,
            //   isActive: _activeSceneIndex == 1,
            //   onTap: () {
            //     setState(() {
            //       _activeSceneIndex = 1;
            //       _acState = true;
            //       _lightState = true;
            //       _tvState = true;
            //       _cameraState = true;
            //     });
            //   },
            // ),
            // const SizedBox(height: 24),
          ],
        ),
      ),
    );
  }
}
