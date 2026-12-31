import 'dart:async';

import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:state_shell/material.dart';
import 'package:state_shell/state_shell.dart';
import 'package:app_template/connect_page.dart';
import 'package:app_template/controls/controls.dart';
import 'package:app_template/mqtt/broker_connection.dart';
import 'package:app_template/screen.dart';
import 'package:app_template/theme/theme.dart';

App app = const App();

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final screen = Screen.parse(
    await rootBundle.loadString('assets/screen.json'),
  );
  final saved = await SharedPreferences.getInstance();
  final broker = BrokerConnection(screen.device);

  app.lightTheme = GradientHomeTheme.lightTheme;
  app.darkTheme = GradientHomeTheme.darkTheme;
  app.run(
    appRoot: () => MaterialApp(
      theme: appTheme(),
      home: Root(screen: screen, broker: broker, saved: saved),
    ),
  );
  app.useSystemTheme();
}

/// The connect screen until a login has worked, then the rooms.
class Root extends StatefulWidget {
  const Root({
    super.key,
    required this.screen,
    required this.broker,
    required this.saved,
  });

  final Screen screen;
  final BrokerConnection broker;
  final SharedPreferences saved;

  @override
  State<Root> createState() => _RootState();
}

class _RootState extends State<Root> {
  // Saved, so a restart (as after each change in the IDE) stays where it was.
  late bool _showRooms =
      widget.screen.login != null ||
      widget.saved.containsKey('address') ||
      (widget.saved.getBool('skipped') ?? false);
  late int _room = widget.saved.getInt('room') ?? 0;
  late Screen _screen = widget.screen;

  /// The IDE hot reloads after it rewrites the screen; read it again.
  @override
  void reassemble() {
    super.reassemble();
    unawaited(_readScreen());
  }

  Future<void> _readScreen() async {
    try {
      final screen = Screen.parse(
        await rootBundle.loadString('assets/screen.json', cache: false),
      );
      if (!mounted) return;
      final changed = screen.login != _screen.login;
      setState(() => _screen = screen);
      if (changed) unawaited(_useBuiltIn());
    } catch (error) {
      // Caught half written; the next reload reads it whole.
      debugPrint('Could not read the screen: $error');
    }
  }

  @override
  void initState() {
    super.initState();
    if (widget.saved.containsKey('address')) {
      widget.broker.connect(
        widget.saved.getString('address')!,
        widget.saved.getString('username') ?? '',
        widget.saved.getString('password') ?? '',
      );
    } else {
      unawaited(_useBuiltIn());
    }
  }

  Timer? _retry;

  @override
  void dispose() {
    _retry?.cancel();
    super.dispose();
  }

  /// Connects with the login built into the app, and keeps trying: the broker
  /// may start later than the app. A typed login always wins.
  Future<void> _useBuiltIn() async {
    _retry?.cancel();
    final login = _screen.login;
    if (login == null || widget.saved.containsKey('address')) return;
    final connected = await widget.broker.connect(
      login.address,
      login.username,
      login.password,
    );
    if (!connected && mounted && _screen.login == login) {
      _retry = Timer(const Duration(seconds: 5), _useBuiltIn);
    }
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: widget.broker,
    builder: (context, _) => _showRooms
        ? HomePage(
                screen: _screen,
                broker: widget.broker,
                selectedRoom: _room,
                onRoomSelected: (room) {
                  widget.saved.setInt('room', room);
                  setState(() => _room = room);
                },
                onSettings: () => setState(() => _showRooms = false),
              )
              .animate(onComplete: (c) => c.repeat(reverse: true))
              .shimmer(
                duration: 14.seconds,
                color: app.currentTheme == "light"
                    ? const Color.fromARGB(62, 218, 225, 240)
                    : const Color.fromARGB(36, 0, 0, 0),
              )
        : ConnectPage(
            broker: widget.broker,
            saved: widget.saved,
            onConnected: () => setState(() => _showRooms = true),
            onBuiltIn: _screen.login == null
                ? null
                : () async {
                    for (final key in ['address', 'username', 'password']) {
                      await widget.saved.remove(key);
                    }
                    unawaited(_useBuiltIn());
                    if (mounted) setState(() => _showRooms = true);
                  },
            onSkip: () {
              _retry?.cancel();
              widget.saved.setBool('skipped', true);
              setState(() => _showRooms = true);
            },
          ),
  );
}

class HomePage extends StatelessWidget {
  const HomePage({
    super.key,
    required this.screen,
    required this.broker,
    required this.selectedRoom,
    required this.onRoomSelected,
    required this.onSettings,
  });

  final Screen screen;
  final BrokerConnection broker;
  final int selectedRoom;
  final ValueChanged<int> onRoomSelected;
  final VoidCallback onSettings;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final room = screen.rooms.isEmpty
        ? null
        : screen.rooms[selectedRoom.clamp(0, screen.rooms.length - 1)];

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
              child: Icon(
                controlIcons[screen.app['icon']] ??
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
                  screen.setting('title', screen.device),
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
            tooltip: 'Connection settings',
            onPressed: onSettings,
            icon: Icon(
              Icons.settings_outlined,
              color: GradientHomeTheme.getTextPrimary(context),
            ),
          ),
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
            if (screen.app['card'] != 'no') ...[
              SystemOverviewCard(
                heading: screen.setting('heading', 'SYSTEM OVERVIEW'),
                icon:
                    controlIcons[screen.app['cardIcon']] ??
                    Icons.wb_sunny_outlined,
                badge: broker.status.name.toUpperCase(),
                title: screen.setting(
                  'cardTitle',
                  room?.name ?? 'No rooms yet',
                ),
                detail:
                    broker.error ??
                    screen.setting('cardText', switch (broker.status) {
                      BrokerStatus.online => 'Connected to the broker',
                      BrokerStatus.connecting => 'Connecting…',
                      BrokerStatus.offline => 'Not connected',
                    }),
              ),
              const SizedBox(height: 18),
            ] else if (broker.error != null) ...[
              // Without the card, a failed connection still has to be seen.
              Text(
                broker.error!,
                style: TextStyle(
                  color: GradientHomeTheme.getTextSecondary(context),
                ),
              ),
              const SizedBox(height: 18),
            ],
            TabsSelector(
              rooms: [for (final room in screen.rooms) room.name],
              selectedIndex: selectedRoom,
              onRoomSelected: onRoomSelected,
            ),
            const SizedBox(height: 28),
            GridView.extent(
              maxCrossAxisExtent: screen.app['size'] == 'compact' ? 220 : 530,
              mainAxisExtent: 200,
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              crossAxisSpacing: 12,
              mainAxisSpacing: 12,
              children: [
                for (final control in room?.controls ?? const <Control>[])
                  ControlCard(
                    key: ValueKey(control.id),
                    control: control,
                    broker: broker,
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
