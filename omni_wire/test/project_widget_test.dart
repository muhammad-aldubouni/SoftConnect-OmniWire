import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:omni_wire/presentation/viewmodels/ide_shell_viewmodel.dart';
import 'package:omni_wire/presentation/widgets/project_widget.dart';
import 'package:omni_wire/services/project/project_service_imp.dart';
import 'package:state_shell/material.dart';

void main() {
  testWidgets(
    'Escape closes the create dialog without using a disposed field',
    (tester) async {
      final vm = IdeShellViewmodel(ProjectServiceLinux());

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(body: ProjectWidget(vm: vm)),
        ),
      );

      await tester.tap(find.text('Project'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('New project'));
      await tester.pumpAndSettle();

      expect(find.text('Create project'), findsOneWidget);
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pumpAndSettle();
      await tester.sendKeyEvent(LogicalKeyboardKey.keyA);
      await tester.pump();

      expect(find.text('Create project'), findsNothing);
      expect(tester.takeException(), isNull);

      await tester.pumpWidget(const SizedBox());
      vm.dispose();
    },
  );
}
