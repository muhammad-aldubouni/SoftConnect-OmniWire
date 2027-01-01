import 'package:flutter_test/flutter_test.dart';
import 'package:omni_wire/presentation/viewmodels/notifications_viewmodel.dart';
import 'package:omni_wire/presentation/widgets/notification_host.dart';
import 'package:state_shell/material.dart';

void main() {
  testWidgets('a notice with a button stays until it is pressed', (
    tester,
  ) async {
    final notices = NotificationsViewmodel();
    var pressed = false;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(body: NotificationHost(vm: notices)),
      ),
    );
    notices.offer('Missing', 'Install', () => pressed = true);
    await tester.pump(const Duration(seconds: 30));
    await tester.tap(find.text('Install'));
    expect(pressed, true);
    await tester.pump(const Duration(seconds: 1));
    expect(find.text('Install'), findsNothing);
  });
}
