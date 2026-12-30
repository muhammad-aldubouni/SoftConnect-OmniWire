import 'package:flutter_test/flutter_test.dart';
import 'package:omni_wire/presentation/viewmodels/notifications_viewmodel.dart';
import 'package:omni_wire/presentation/widgets/notification_host.dart';
import 'package:state_shell/material.dart';

void main() {
  testWidgets('success hides by itself, errors stay until closed', (
    tester,
  ) async {
    final vm = NotificationsViewmodel();
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(body: NotificationHost(vm: vm)),
      ),
    );
    vm.success('Saved');
    vm.error('Broke');
    vm.error('Broke');
    await tester.pumpAndSettle();
    expect(find.text('Saved'), findsOneWidget);
    expect(find.text('Broke'), findsOneWidget);

    await tester.pump(NotificationsViewmodel.lifetime);
    await tester.pumpAndSettle(NotificationsViewmodel.fade);
    expect(find.text('Saved'), findsNothing);
    expect(find.text('Broke'), findsOneWidget);

    await tester.tap(find.byTooltip('Dismiss'));
    await tester.pumpAndSettle(NotificationsViewmodel.fade);
    expect(find.text('Broke'), findsNothing);
    vm.dispose();
  });
}
