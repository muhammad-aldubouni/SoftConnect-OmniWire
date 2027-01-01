import 'dart:io';

import 'package:state_shell/material.dart' show ThemeMode;
import 'package:flutter_test/flutter_test.dart';
import 'package:omni_wire/presentation/viewmodels/appearance_viewmodel.dart';
import 'package:omni_wire/services/appearance/appearance_service_imp.dart';

void main() {
  test('the appearance is kept from one run to the next', () {
    final folder = Directory.systemTemp.createTempSync('omni-look-');
    addTearDown(() => folder.deleteSync(recursive: true));
    final file = File('${folder.path}/config/appearance.json');
    final used = <ThemeMode>[];
    AppearanceViewmodel start() =>
        AppearanceViewmodel(AppearanceServiceImp(file), useTheme: used.add);

    final first = start();
    expect(first.theme, ThemeMode.system);
    first.setTheme(ThemeMode.dark);
    first.setGlassPanels(false);
    first.setAnimations(false);

    final again = start()..applyTheme();
    expect(used.last, ThemeMode.dark);
    expect(again.glassPanels, false);
    expect(again.animations, false);

    file.writeAsStringSync('not json');
    expect(start().theme, ThemeMode.system);
    again.setGlassPanels(true);
  });
}
