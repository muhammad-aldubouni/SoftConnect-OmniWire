import 'dart:convert';
import 'dart:io';

import 'package:flutter/services.dart';

import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:app_template/connect_page.dart';
import 'package:state_shell/material.dart';
import 'package:app_template/main.dart';
import 'package:app_template/mqtt/broker_connection.dart';
import 'package:app_template/screen.dart';

class _Broker extends BrokerConnection {
  _Broker() : super('demo') {
    status = BrokerStatus.online;
  }

  final sent = <(String, String, bool)>[];

  @override
  void send(String id, String value, {required bool retain}) =>
      sent.add((id, value, retain));
}

Screen _sample() => Screen.parse(File('assets/screen.json').readAsStringSync());

/// Accepts any login.
class _Login extends BrokerConnection {
  _Login() : super('demo');

  int logins = 0;

  @override
  Future<bool> connect(String address, String username, String password) async {
    logins++;
    status = BrokerStatus.online;
    notifyListeners();
    return true;
  }
}

void main() {
  testWidgets('connect page first, then the rooms', (tester) async {
    SharedPreferences.setMockInitialValues({});
    final saved = await SharedPreferences.getInstance();
    Future<void> open(_Login broker) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Root(
            key: UniqueKey(),
            screen: _sample(),
            broker: broker,
            saved: saved,
          ),
        ),
      );
      await tester.pump(const Duration(seconds: 1));
    }

    await open(_Login());
    await tester.enterText(find.byType(TextField).at(0), 'ws://host:1');
    await tester.tap(find.text('Connect'));
    await tester.pump(const Duration(seconds: 1));
    expect(find.byType(Switch), findsOneWidget);
    expect(saved.getString('address'), 'ws://host:1');

    final again = _Login();
    await open(again);
    expect(again.logins, 1);
    expect(find.byType(ConnectPage), findsNothing);
    await tester.pumpWidget(const SizedBox()); // ends the repeating shimmer
  });

  testWidgets('the rooms can be seen without a broker', (tester) async {
    SharedPreferences.setMockInitialValues({});
    final saved = await SharedPreferences.getInstance();
    Widget app() => MaterialApp(
      home: Root(
        key: UniqueKey(),
        screen: _sample(),
        broker: _Login(),
        saved: saved,
      ),
    );
    await tester.pumpWidget(app());
    await tester.tap(find.text('Skip for now'));
    await tester.pump(const Duration(seconds: 1));
    expect(find.byType(ConnectPage), findsNothing);
    await tester.pumpWidget(app()); // as after a restart
    await tester.pump(const Duration(seconds: 1));
    expect(find.byType(ConnectPage), findsNothing);
    await tester.pumpWidget(const SizedBox());
  });

  for (final size in ['wide', 'compact']) {
    testWidgets('new controls and app settings, $size', (tester) async {
      tester.view.physicalSize = const Size(390, 1400);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final broker = _Broker();
      final screen = Screen.parse('''
{"device": "demo",
 "app": {"title": "My Home", "heading": "HELLO", "cardText": "Welcome",
         "size": "$size"},
 "rooms": [{"name": "Hall", "controls": [
  {"id": "stepper_1", "type": "stepper", "min": "16", "max": "30", "step": "2"},
  {"id": "choice_2", "type": "choice", "option1": "Off", "option2": "Low",
   "option3": "High", "option4": ""},
  {"id": "hold_3", "type": "hold", "label": "Gate"}
 ]}]}
''');
      await tester.pumpWidget(
        MaterialApp(
          home: HomePage(
            screen: screen,
            broker: broker,
            selectedRoom: 0,
            onRoomSelected: (_) {},
            onSettings: () {},
          ),
        ),
      );
      for (final text in ['My Home', 'HELLO', 'Welcome']) {
        expect(find.text(text), findsOneWidget);
      }
      await tester.tap(find.byTooltip('More'));
      await tester.tap(find.text('Low'));
      final gesture = await tester.startGesture(
        tester.getCenter(find.text('Gate')),
      );
      await tester.pump();
      await gesture.up();
      await tester.pump();
      expect(broker.sent, [
        ('stepper_1', '18', true),
        ('choice_2', 'Low', true),
        ('hold_3', '1', false),
        ('hold_3', '0', false),
      ]);
      expect(find.byType(ChoiceChip), findsNWidgets(3));
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('a hot reload shows the new screen', (tester) async {
    SharedPreferences.setMockInitialValues({'skipped': true});
    final saved = await SharedPreferences.getInstance();
    await tester.pumpWidget(
      MaterialApp(
        home: Root(screen: _sample(), broker: _Login(), saved: saved),
      ),
    );
    await tester.pump(const Duration(seconds: 1));
    final changed = File(
      'assets/screen.json',
    ).readAsStringSync().replaceFirst('Living Room', 'Garden');
    tester.binding.defaultBinaryMessenger.setMockMessageHandler(
      'flutter/assets',
      (_) async => ByteData.sublistView(utf8.encode(changed)),
    );
    addTearDown(
      () => tester.binding.defaultBinaryMessenger.setMockMessageHandler(
        'flutter/assets',
        null,
      ),
    );

    // Finishes only once a frame has been drawn.
    final reassembled = tester.binding.reassembleApplication();
    await tester.pump();
    await reassembled;
    await tester.pump(const Duration(seconds: 1));
    expect(find.text('Garden'), findsWidgets);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('a built-in login connects without typing', (tester) async {
    SharedPreferences.setMockInitialValues({});
    final saved = await SharedPreferences.getInstance();
    final broker = _Login();
    await tester.pumpWidget(
      MaterialApp(
        home: Root(
          screen: Screen.parse(
            '{"device":"demo","rooms":[],"login":{"address":"ws://h:1",'
            '"username":"u","password":"p"}}',
          ),
          broker: broker,
          saved: saved,
        ),
      ),
    );
    await tester.pump(const Duration(seconds: 1));
    expect(broker.logins, 1);
    expect(find.byType(ConnectPage), findsNothing);
    expect(saved.getString('password'), isNull); // not copied
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('each control sends its own value', (tester) async {
    tester.view.physicalSize = const Size(390, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final broker = _Broker();

    await tester.pumpWidget(
      MaterialApp(
        home: HomePage(
          screen: _sample(),
          broker: broker,
          selectedRoom: 0,
          onRoomSelected: (_) {},
          onSettings: () {},
        ),
      ),
    );

    Future<void> use(Finder finder) async {
      await tester.scrollUntilVisible(
        finder,
        100,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.pump(const Duration(milliseconds: 300));
      await tester.tap(finder);
      await tester.pump(const Duration(milliseconds: 300));
    }

    await use(find.byType(Switch));
    await use(find.byType(Slider)); // tapped in the middle
    await use(find.text('Open door'));

    expect(broker.sent, [
      ('lamp', '1', true),
      ('fan', '50', true),
      ('door', 'open', false),
    ]);
    expect(tester.takeException(), isNull);
  });
}
